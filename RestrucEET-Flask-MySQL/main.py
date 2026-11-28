import os
import locale
import jwt
import logging
import threading
from waitress import serve
# El worker que sincroniza pedidos desde el ERP de la empresa no forma parte de
# esta versión del proyecto. Si existe un worker.py junto a main.py se usa; si no,
# la aplicación arranca solo con su base de datos propia.
try:
    from worker import ejecutar_worker
except ImportError:
    ejecutar_worker = None
from logging.handlers import RotatingFileHandler
from datetime import timedelta, datetime
from dotenv import load_dotenv
from flask_babel import Babel
from flask import Flask, request, jsonify, render_template, redirect, url_for, session, send_from_directory
from flask_login import LoginManager, UserMixin, login_user, login_required, logout_user, current_user
from cryptography.fernet import Fernet
from db.db import conectar_db, sp_uno
from werkzeug.security import generate_password_hash, check_password_hash
from routes.extensions import cache
from routes.admin.admin import admin_bp
from routes.operadores.Operador import operador 
from routes.operadores.podium import operador_podium
from routes.operadores.pedidos import operador_pedidos
from routes.operadores.incidencias import operador_incidencias
from routes.operadores.etiquetas import operador_etiquetas
from routes.admin.estadisticas import admin_estadistica
from routes.admin.solicitud_resurtido import admin_soli_rs
from routes.choferes.Chofer import chofer
from routes.embarque.embarque import embarque
from routes.embarque.tracking import tracking
from routes.vendedores.tracking import tracking_bp
from routes.vendedores.vendedores import vendedores_bp
from routes.admin.ecommerce import ecommerce
from routes.asistente.asistente import asistente_bp, inyectar_widget

load_dotenv() # Carga variables de entorno desde un archivo .env
# Instalar dependencias necesarias: pip install -r requirements.txt
# Asegúrate de tener wkhtmltopdf instalado (ruta configurable con WKHTMLTOPDF_PATH en el .env).

UPLOAD_FOLDER = 'uploads/evidencias'
BASE_PDF_PATH = r'PDFs\ordenes'
EXCEL_FOLDER = 'Excel'
    
app = Flask(__name__)

# --- INICIO CONFIGURACIÓN DE CACHÉ (AFUERA DEL IF) ---
cache.init_app(app, config={
    'CACHE_TYPE': 'SimpleCache',  # Guarda en memoria RAM (No necesita carpetas)
    'CACHE_DEFAULT_TIMEOUT': 3600 # Guardará la info por 1 hora
})
# --- FIN CONFIGURACIÓN DE CACHÉ ---
cache.app = app
# --- CONFIGURACIONES GLOBALES DE LA APP ---
app.config['UPLOAD_FOLDER'] = UPLOAD_FOLDER
app.config['BASE_PDF_PATH'] = BASE_PDF_PATH
app.config['EXCEL_FOLDER'] = EXCEL_FOLDER
app.secret_key = os.getenv("FLASK_SECRET_KEY")
app.logger.setLevel(logging.INFO)

# Le dice al navegador que guarde en caché las imágenes, CSS y JS por 30 días
app.config['SEND_FILE_MAX_AGE_DEFAULT'] = timedelta(days=30)

@app.url_defaults
def agregar_version_estaticos(endpoint, values):
    if endpoint == 'static' and 'filename' in values:
        ruta = os.path.join(app.static_folder, values['filename'])
        try:
            values['v'] = int(os.path.getmtime(ruta))
        except OSError:
            pass

# Registrar Blueprint de admin
app.register_blueprint(admin_bp)
app.register_blueprint(operador)
app.register_blueprint(operador_podium)
app.register_blueprint(operador_pedidos)
app.register_blueprint(operador_incidencias)
app.register_blueprint(operador_etiquetas)


app.register_blueprint(admin_estadistica)
app.register_blueprint(admin_soli_rs)

app.register_blueprint(chofer)
app.register_blueprint(embarque)
app.register_blueprint(tracking)
app.register_blueprint(tracking_bp)
app.register_blueprint(vendedores_bp)
app.register_blueprint(ecommerce)
app.register_blueprint(asistente_bp)

# Asistente de ayuda con IA: agrega el widget de chat a las pantallas internas
app.after_request(inyectar_widget)
app.config['JSONIFY_PRETTYPRINT_REGULAR'] = True

# Esto creará un archivo llamado 'errores_servidor.log'.
# Si el archivo llega a 5MB, creará uno nuevo automáticamente (hasta 5 archivos).
log_formatter = logging.Formatter('%(asctime)s - %(levelname)s - %(message)s')
log_handler = RotatingFileHandler('errores_servidor.log', maxBytes=5000000, backupCount=5)
log_handler.setFormatter(log_formatter)

# Agregamos el logger a Flask
app.logger.addHandler(log_handler)
app.logger.setLevel(logging.INFO)

babel = Babel(app)

# token encryption keys
app.config['JWT_SECRET_KEY'] = os.getenv("JWT_SECRET_KEY")
app.config['JWT_REFRESH_SECRET_KEY'] = os.getenv("JWT_REFRESH_SECRET_KEY")
app.config['TOKEN_ENCRYPT_KEY'] = os.getenv("TOKEN_ENCRYPT_KEY").encode() # Clave de encriptación para refresh tokens (debe ser de 32 bytes y base64 url-safe)
app.config['REMEMBER_COOKIE_DURATION'] = timedelta(hours=12) # El "recuerdo" dura un turno
app.config['REMEMBER_COOKIE_HTTPONLY'] = True
app.config['REMEMBER_COOKIE_SECURE'] = False # Cambiar a True si usas HTTPS

login_manager = LoginManager()
login_manager.init_app(app)
login_manager.login_view = 'login'

#  Se define la ruta para la base de datos
ORDER_DIRECTION = os.path.dirname(os.path.abspath(__file__))
ORDER_DATABASE = os.path.join(ORDER_DIRECTION, 'ORDER_DATABASE')

# Convertir a ruta absoluta dentro del proyecto
EXCEL_FOLDER_PATH = os.path.join(app.root_path, app.config['EXCEL_FOLDER'])
os.makedirs(EXCEL_FOLDER_PATH, exist_ok=True)

# Fechas en español: se prueba el locale de Linux, de México y el nombre que usa Windows.
for _nombre_locale in ('es_ES.UTF-8', 'es_MX.UTF-8', 'Spanish_Spain.1252', 'es_ES'):
    try:
        locale.setlocale(locale.LC_TIME, _nombre_locale)
        break
    except locale.Error:
        continue

cipher = Fernet(app.config['TOKEN_ENCRYPT_KEY'])

def encrypt_token(token):
    return cipher.encrypt(token.encode()).decode()

def decrypt_token(token):
    return cipher.decrypt(token.encode()).decode()
# Función para generar los dos tokens (Access Token y Refresh Token)
def generar_tokens(user_id, role):

    access_payload = {
        'user_id': user_id,
        'role': role,
        'exp': datetime.utcnow() + timedelta(seconds=30)
    }

    refresh_payload = {
        'user_id': user_id,
        'role': role,
        'exp': datetime.utcnow() + timedelta(hours=3)
    }

    access_token = jwt.encode(access_payload, app.config['JWT_SECRET_KEY'], algorithm="HS256")
    refresh_token = jwt.encode(refresh_payload, app.config['JWT_REFRESH_SECRET_KEY'], algorithm="HS256")

    # 🔐 Encriptar refresh
    refresh_encriptado = encrypt_token(refresh_token)

    guardar_refresh_token_sp(role, user_id, refresh_encriptado)

    return access_token, refresh_token

# Se define la clase "User" para usar Flask-Login
class User(UserMixin):
    def __init__(self, id, nombre, apellido, correo, role, sub_rol='General'):
        self.id = f"{role}-{id}"  # ID único con rol incluido
        self.role = role
        self.sub_rol = sub_rol
        self.real_id = id
        self.nombre = nombre
        self.apellido = apellido
        self.correo = correo
    
def guardar_refresh_token_sp(user_type, user_id, refresh_token):
    expires = datetime.utcnow() + timedelta(minutes=5)
    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor()
        cursor.callproc("sp_guardar_refresh_token", [user_type, user_id, refresh_token, expires])
        conn.commit()
    except Exception as e:
        if conn: conn.rollback()
        print(f"Error guardando token: {e}")

    finally:
        # 1. Aspirar SPs
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except: pass
            
        # 2. Cerrar cursor de forma aislada
        if cursor:
            try:
                cursor.close()
            except: pass
            
        # 3. EL VERDADERO SALVAVIDAS: Devolver al Pool garantizado
        if conn: 
            try:
                conn.close()
            except: pass

# Filtro de Jinja2 para formatear fechas
@app.template_filter('fecha_legible')
def fecha_legible(value):
    if not value:
        return ""
    if isinstance(value, str):
        # Convertir string a datetime
        value = datetime.strptime(value, "%Y-%m-%d %H:%M:%S")
    # Formato:
    return value.strftime("%A, %d de %B de %Y").capitalize()

# Hash de relleno: si el correo no existe igual se ejecuta una verificación, así el
# tiempo de respuesta no revela qué correos están registrados.
_HASH_RELLENO = generate_password_hash("contrasena-de-relleno")


def _contrasena_valida(hash_guardado, contrasena):
    if not contrasena:
        return False
    if not hash_guardado:
        check_password_hash(_HASH_RELLENO, contrasena)
        return False
    try:
        return check_password_hash(hash_guardado, contrasena)
    except (ValueError, TypeError):
        # Valor que no es un hash válido (p. ej. contraseña en texto plano sin migrar)
        return False


# Función para validar usuario (admin u operador)
def validar_usuario(correo, contrasena):
    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # Las contraseñas se guardan con hash (werkzeug). El SP solo busca al usuario
        # activo por correo y la verificación del hash se hace aquí.
        admin = sp_uno(cursor, 'sp_obtener_admin_login', [correo])
        if admin and _contrasena_valida(admin.get('contrasena'), contrasena):
            # Atrapa el rol de la BD, si viene vacío le asigna 'General'
            rol_especifico = admin.get('rol', 'General') 
            return User(
                id=admin['id'], 
                nombre=admin['nombre'], 
                apellido=admin['apellido'], 
                correo=admin['correo'], 
                role='admin', 
                sub_rol=rol_especifico # <--- SE LO PASAMOS AL USUARIO
            )
        operador = sp_uno(cursor, 'sp_obtener_operador_login', [correo])
        if operador and _contrasena_valida(operador.get('contrasena'), contrasena):
            return User(id=operador['id'], nombre=operador['nombre'], apellido=operador['apellido'], correo=operador['correo'], role='operador')

        return None
    except Exception as e:
        print(f"Error en BD validar_usuario: {e}")
        return None
    
    finally:
        # 1. Aspirar SPs
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except: pass
            
        # 2. Cerrar cursor de forma aislada
        if cursor:
            try:
                cursor.close()
            except: pass
            
        # 3. EL VERDADERO SALVAVIDAS: Devolver al Pool garantizado
        if conn: 
            try:
                conn.close()
            except: pass

# Cargar usuario desde sesión
@login_manager.user_loader
def load_user(user_id):
    #  Evita crash si el ID no tiene rol (sesiones viejas)
    if '-' not in user_id:
        return None

    role, real_id = user_id.split('-', 1)

    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)

    try:
        if role == 'admin':
            cursor.callproc('sp_obtener_admin_por_id', [real_id])
            for result in cursor.stored_results():
                admin = result.fetchone()
                result.fetchall() # 🧹 ESTA LÍNEA ASPIRA LA BASURA FANTASMA
                if admin:
                    rol_especifico = admin.get('rol', 'General')
                    return User(
                        id=admin['id'],
                        nombre=admin['nombre'],
                        apellido=admin['apellido'],
                        correo=admin['correo'],
                        role='admin',
                        sub_rol=rol_especifico # <--- SE LO PASAMOS AQUÍ TAMBIÉN
                    )

        elif role == 'operador':
            cursor.callproc('sp_obtener_operador_por_id', [real_id])
            for result in cursor.stored_results():
                operador = result.fetchone()
                result.fetchall() # 🧹 ESTA LÍNEA ASPIRA LA BASURA FANTASMA
                if operador:
                    return User(
                        id=operador['id'],
                        nombre=operador['nombre'],
                        apellido=operador['apellido'],
                        correo=operador['correo'],
                        role='operador'
                    )
                
    finally:
        # 1. Aspirar SPs
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except: pass
            
        # 2. Cerrar cursor de forma aislada
        if cursor:
            try:
                cursor.close()
            except: pass
            
        # 3. EL VERDADERO SALVAVIDAS: Devolver al Pool garantizado
        if conn: 
            try:
                conn.close()
            except: pass

    return None

# Ruta para definir el login como ruta raiz y posteriormente redirigir según el rol
@app.route('/', methods=['GET', 'POST'])
def index():

    if current_user.is_authenticated:

        if current_user.role == 'admin':

            match current_user.sub_rol:
                case 'Logistica':
                    return redirect(url_for('embarque.logistica'))

                case 'Ecommerce':
                    return redirect(url_for('ecommerce.Ecommerce_pedidos'))
                case _:
                    return redirect(url_for('admin_bp.admin_menu'))

        else:
            return redirect(url_for('operador.operador_menu'))

    return redirect(url_for('login'))

@app.route('/sw.js')
def serve_sw():
    # Sirve el Service Worker desde la carpeta static pero en la ruta raíz
    return send_from_directory(app.static_folder, 'sw.js', mimetype='application/javascript')

@app.route('/manifest.json')
def serve_manifest():
    return send_from_directory(app.static_folder, 'manifest.json', mimetype='application/json')

# Ruta para login de usuarios (admin u operador)
@app.route('/login', methods=['GET', 'POST'])
def login():
    error = None

    if request.method == 'POST':
        try:
            if request.is_json:
                data = request.get_json()
                correo = data.get('correo')
                contrasena = data.get('contrasena')
            else:
                correo = request.form.get('correo')
                contrasena = request.form.get('contrasena')

            usuario = validar_usuario(correo, contrasena)

            if usuario:
                login_user(usuario)
                access, refresh = generar_tokens(
                    usuario.real_id,
                    usuario.role
                )

                # DETERMINAR EL DESTINO SEGÚN EL ROL
                match usuario.role:
                    case 'admin':
                        match usuario.sub_rol:
                            case 'Logistica':
                                destino = url_for('embarque.logistica')

                            case 'Ecommerce':
                                destino = url_for('ecommerce.Ecommerce_pedidos')
                            case _:
                                destino = url_for('admin_bp.admin_menu')

                    case _:
                        destino = url_for('operador.operador_menu')

                if request.is_json:
                    return jsonify({
                        'access_token': access,
                        'refresh_token': refresh,
                        'redirect': destino
                    }), 200

                return redirect(destino)

            error = "Correo o contraseña incorrectos"

            if request.is_json:
                return jsonify({"error": error}), 401

        except Exception as e:
            correo_intento = locals().get('correo', 'Desconocido')
            app.logger.error(
                f"Error crítico en login "
                f"(Usuario: {correo_intento}): {str(e)}"
            )

            error = "Ocurrió un error interno en el servidor."

            if request.is_json:
                return jsonify({"error": error}), 500

    return render_template('login.html', error=error)

# Esta es la ruta que el navegador llamará "en silencio" para no cerrar la sesión
@app.route('/api/refresh', methods=['POST'])
def refresh_session():
    data = request.get_json()
    token_recibido = data.get('refresh_token')
    
    try:
        # 1️⃣ Validar firma y caducidad primero
        # Al decodificar con éxito, garantizamos que el token lo emitimos nosotros
        # y que el tiempo de expiración aún es válido.
        decoded = jwt.decode(
            token_recibido,
            app.config['JWT_REFRESH_SECRET_KEY'],
            algorithms=["HS256"]
        )

        user_id = decoded['user_id']
        role = decoded['role']

        # 💡 SOLUCIÓN MULTI-DISPOSITIVO: 
        # Eliminamos la validación contra la base de datos (sp_obtener_refresh_token). 
        # Al confiar en la firma criptográfica del JWT, permitimos que la computadora 
        # y múltiples handhelds tengan sesiones válidas al mismo tiempo sin "pisarse" entre sí.

        # 5️⃣ Generar nuevo access token
        new_access = jwt.encode({
            'user_id': user_id,
            'role': role,
            'exp': datetime.utcnow() + timedelta(seconds=30)
        }, app.config['JWT_SECRET_KEY'], algorithm="HS256")

        return jsonify({"access_token": new_access}), 200

    except jwt.ExpiredSignatureError:
        return jsonify({"error": "El refresh token ha expirado"}), 401
    except jwt.InvalidTokenError:
        return jsonify({"error": "Token inválido o corrupto"}), 401
    except Exception as e:
        app.logger.error(f"Error inesperado en refresh: {str(e)}")
        return jsonify({"error": "Error interno del servidor"}), 500

# Ruta para logout donde se cierra la sesión
@app.route('/logout')
@login_required
def logout():
    logout_user()
    session.clear()  
    return redirect(url_for('login'))




"""""""""""   """
# Ruta para obtener registros vía QR
# @app.route('/api/qr_registros/<orden_surtido>', methods=['GET'])
# @login_required
# def qr_registros(orden_surtido):
#   order_id = request.args.get('order_id')
#    if not order_id:
#        return jsonify({"error": "Falta order_id"}), 400

    # 1. Declarar vacías al inicio
#    conn = None
#    cursor = None

#    try:
#        conn = conectar_db()
#        cursor = conn.cursor(dictionary=True)

        # Llamar al SP que obtiene los registros del pedido
#        cursor.callproc('sp_llamar_registros_PDF', [order_id])
#        registros = next(cursor.stored_results()).fetchall()

        # BORRAMOS LOS CLOSE() QUE ESTABAN AQUÍ ADENTRO

        # Devolver JSON con los registros
#        return jsonify({
#            "orden_surtido": orden_surtido,
#            "order_id": order_id,
#            "registros": registros
#        })

#    except Exception as e:
#        return jsonify({"error": str(e)}), 500

#    finally:
        # 1. Aspirar SPs
#        if cursor: 
#            try:
#                for _r in cursor.stored_results():
#                    _r.fetchall()
#            except: pass
            
        # 2. Cerrar cursor de forma aislada
#        if cursor:
#            try:
#                cursor.close()
#            except: pass
            
        # 3. EL VERDADERO SALVAVIDAS: Devolver al Pool garantizado
#        if conn: 
#            try:
#                conn.close()
#            except: pass


if __name__ == '__main__':
    # 2. Creamos el "asistente invisible" (Hilo) y le pasamos tu función del worker
    if ejecutar_worker is not None:
        hilo_sincronizacion = threading.Thread(target=ejecutar_worker)
        
        # 3. Lo marcamos como "Daemon" para que se apague automáticamente cuando apagues el servidor
        hilo_sincronizacion.daemon = True 
        
        # 4. Le damos la orden de arrancar
        hilo_sincronizacion.start()
    
    # 5. Finalmente, arrancamos tu servidor web de Flask optimizado para mayor tráfico
    print("Servidor de producción iniciado en el puerto 8002...") 
    
    serve(
        app, 
        host='0.0.0.0', 
        port=8002, 
        threads=32,             # Aumentado: Permite procesar más peticiones al mismo tiempo
        connection_limit=200   # Añadido: Aumenta el límite máximo de clientes conectados a la vez
    )