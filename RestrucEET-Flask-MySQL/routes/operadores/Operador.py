from flask import Blueprint, current_app, flash, json, render_template, request, redirect, url_for
from flask_login import login_required, current_user
from werkzeug.utils import  secure_filename
from PIL import Image 
from db.db import conectar_db, sp_uno, sp_todos
from datetime import datetime
from routes.operadores.utils import parsear_qr_desde_mysql, numeros_clientes_express
import os
import re
# from weasyprint import HTML  # ⚠️ Comentado: No se usa en este archivo

UPLOAD_FOLDER = 'uploads/evidencias'
operador = Blueprint('operador', __name__, url_prefix='/operador')
ALLOWED_EXTENSIONS = {'png', 'jpg', 'jpeg'}

def obtener_datos_cronometro(cursor, order_id):
    """
    Función auxiliar para centralizar la obtención de métricas de tiempo
    y evitar código repetido en las rutas del operador.
    """
    if not order_id:
        return {
            "started_at": "",
            "elapsed_seconds": 0,
            "tiempo_perdido": 0,
            "status_pedido": "Pendiente"
        }

    cursor.callproc('sp_obtener_info_pedido', [order_id])
    info_pedido = safe_fetch_one(cursor)

    started_at_str = ""
    elapsed_seconds = 0
    tiempo_perdido = 0
    status_pedido = "Pendiente"

    if info_pedido:
        status_pedido = info_pedido.get('status', 'Pendiente')
        tiempo_perdido = info_pedido.get('tiempo_pausado_segundos', 0)
        started_at_db = info_pedido.get('started_at')
        
        if started_at_db:
            started_at_str = started_at_db.isoformat()
            diferencia = datetime.now() - started_at_db
            elapsed_seconds = int(diferencia.total_seconds())
            if elapsed_seconds < 0: 
                elapsed_seconds = 0

    return {
        "started_at": started_at_str,
        "elapsed_seconds": elapsed_seconds,
        "tiempo_perdido": tiempo_perdido,
        "status_pedido": status_pedido
    }

def safe_fetch_one(cursor):
    res = None
    for result in cursor.stored_results():
        if not res: res = result.fetchone()
        result.fetchall() # 🧹 Aspira la basura de MySQL automáticamente
    return res

def safe_fetch_all(cursor):
    res = []
    for result in cursor.stored_results():
        if not res: res = result.fetchall()
        else: result.fetchall() # 🧹 Aspira la basura de MySQL automáticamente
    return res

# Filtro de Jinja2 para generar series consecutivas
def generar_serie_consecutiva(serie_base, incremento):
    # Buscamos el grupo de números al final del código (ej: '943055')
    match = re.search(r'(\d+)$', serie_base)
    if match:
        numero_texto = match.group(1)
        # Calculamos el nuevo número
        nuevo_numero = int(numero_texto) + incremento
        # Lo convertimos a texto manteniendo los ceros a la izquierda (padding)
        nuevo_texto = str(nuevo_numero).zfill(len(numero_texto))
        # Reconstruimos el código: Prefijo + Nuevo Número
        return serie_base[:match.start()] + nuevo_texto
    return serie_base # Si no tiene números, devuelve la original

# Función para obtener catálogo de cajas
def obtener_catalogo_cajas():
    # 1. Declarar vacías al inicio
    conn = None
    cursor = None
    
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 1. Traer cajas
        cursor.callproc('sp_obtener_catalogo_disponible')
        cajas = safe_fetch_all(cursor)

        for c in cajas:
            c['tipo_contenedor'] = 'caja'
            c['es_pallet'] = 0

        # 2. Traer pallets
        cursor.callproc('sp_obtener_catalogo_disponible_pallets')
        pallets = safe_fetch_all(cursor)

        for p in pallets:
            p['tipo_contenedor'] = 'pallet'
            p['es_pallet'] = 1

        # BORRAMOS LOS CLOSE() DE AQUÍ

        return cajas + pallets

    except Exception as e:
        print(f"Error al obtener catálogo: {e}")
        return []
        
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
    
# Función para procesar y guardar imágenes optimizadas (antes de peso y después de peso)
def procesar_y_guardar_imagen(file_storage, ruta_destino, max_size=(1280, 720), calidad=85):

    img = Image.open(file_storage)

    # Evitar problemas con PNG / transparencia
    if img.mode in ("RGBA", "P"):
        img = img.convert("RGB")

    # Redimensionar manteniendo proporción
    img.thumbnail(max_size, Image.LANCZOS)

    # Guardar optimizada
    img.save(
        ruta_destino,
        "JPEG",
        quality=calidad,
        optimize=True
    )
    
# Función auxiliar para obtener la caja actual
def obtener_caja_actual(order_id):
    # 1. Declarar vacías al inicio
    conn = None
    cursor = None
    
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        
        cursor.callproc('sp_obtener_siguiente_caja', [order_id])
        caja = None
        for result in cursor.stored_results():
            caja = result.fetchone()
            
        # BORRAMOS LOS CLOSE() DE AQUÍ
            
        return caja
        
    except Exception as e:
        # Si falla, imprimimos el error y regresamos None para que el sistema no explote
        print(f"Error al obtener la caja actual para order_id {order_id}: {e}")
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

# Ruta para el menú principal del operador
@operador.route('/')
@login_required
def operador_menu():
    if current_user.role != 'operador':
        return "Acceso denegado", 403
        
    conn = None
    cursor = None
    tipo_empleado = 'Almacen' # Por defecto

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        
        # Consultamos qué tipo de empleado es el que acaba de entrar
        resultado = sp_uno(cursor, 'sp_obtener_datos_operador', [current_user.real_id])
        
        if resultado and resultado['tipo_empleado']:
            tipo_empleado = resultado['tipo_empleado']
            
    except Exception as e:
        print(f"Error al verificar tipo de operador: {e}")
    finally:
        if cursor: cursor.close()
        if conn: conn.close()

    # ¡LA MAGIA DE LA REDIRECCIÓN AQUÍ!
    if tipo_empleado == 'Chofer':
        return redirect(url_for('chofer.chofer_buscar'))
    else:
        return redirect(url_for('operador_pedidos.operador_ver_pedidos'))

def allowed_file(filename):
    return '.' in filename and \
           filename.rsplit('.', 1)[1].lower() in ALLOWED_EXTENSIONS


# Ruta para gestionar cambio de serie y de status 
@operador.route('/api/actualizar_registro', methods=['GET', 'POST'])
@login_required
def actualizar_registro():
    # 1. Declarar conexión y cursor vacíos al inicio
    conn = None
    cursor = None

    if request.method == "POST":
        # Datos necesarios para ambos procesos
        old_series = request.form.get('old_series')      
        new_series = request.form.get('new_series')      
        status_pos = request.form.get('status_pos')      
        order_id = request.form.get('order_id')

        if old_series and new_series and status_pos and order_id:
            try:
                conn = conectar_db()
                cursor = conn.cursor()

                # Cambiar estatus del registro
                cursor.callproc(
                    'sp_cambiar_status_registro',
                    [old_series, int(status_pos)]
                )

                # Actualizar el series_code
                cursor.callproc(
                    'sp_actualizar_series_code',
                    [old_series, new_series]
                )

                # Si ambos procedimientos terminan con éxito, guardamos cambios
                conn.commit()
                
                # BORRAMOS LOS CLOSE() DE AQUÍ

                # Redirigir para ver la tabla actualizada
                return redirect(url_for('operador.insert_new_series', order_id=order_id))

            except Exception as err:
                # 🚨 En caso de error, deshacer cambios para no dejar datos a medias
                if conn:
                    conn.rollback()
                
                return render_template(
                    "operadores/actualizarRegistro.html",
                    message=f"Error: {str(err)}",
                    old_series=old_series,
                    new_series=new_series,
                    status_pos=status_pos,
                    order_id=order_id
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
        else:
            message = "Faltan datos obligatorios."
            return render_template(
                "operadores/actualizarRegistro.html",
                message=message,
                old_series=old_series,
                new_series=new_series,
                status_pos=status_pos,
                order_id=order_id
            )

    # --- LÓGICA PARA EL GET (Solo muestra el formulario) ---
    order_id = request.args.get('order_id')
    series_code = request.args.get('series_code')

    return render_template(
        "operadores/actualizarRegistro.html",
        old_series=series_code,
        new_series='',
        status_pos='1',
        order_id=order_id,
        message=None
    )

# Ruta para insertar nuevas series (Registro principal de surtido)
@operador.route('/api/insert_new_series', methods=['GET', 'POST'])
@login_required
def insert_new_series():    
    message = None
    started_at_str = None 
    status_pedido = None
    order_id = request.values.get('order_id')
    upc_actual = request.values.get('upc')
    orden_surtido1 = request.values.get('orden_surtido1')
    print_pdf_id = request.args.get('print_pdf_id')
    
    # 1. Declarar variables de conexión al inicio para todo el ciclo de la ruta
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        
        if (not orden_surtido1 or str(orden_surtido1).lower() == 'none') and order_id:
            cursor.callproc('sp_admin_ver_pedido_detalle', [order_id])
            pedido_info = safe_fetch_one(cursor)
            if pedido_info: 
                orden_surtido1 = pedido_info['orden_surtido']

        # Obtenemos la caja actual usando la conexión ya abierta
        caja_data = obtener_caja_actual(order_id)
        
        # ==========================================
        # 🔵 PROCESO DE REGISTRO (POST)
        # ==========================================
        if request.method == "POST" and caja_data:
            upc_input = request.form.get('upc') or upc_actual
            status_pos = request.form.get('status_pos')
            id_pedido_caja_actual = caja_data['id'] 
            
            # Lógica para detectar si es caja o pallet desde el formulario
            cat_raw = request.form.get('id_catalogo_caja')
            id_catalogo_caja = None
            es_pallet_nuevo = caja_data.get('es_pallet', 0)
            
            if cat_raw:
                if '-' in str(cat_raw):
                    tipo_c, id_c = str(cat_raw).split('-')
                    id_catalogo_caja = int(id_c)
                    es_pallet_nuevo = 1 if tipo_c == 'pallet' else 0
                else:
                    id_catalogo_caja = int(cat_raw)

            try:
                cantidad = int(request.form.get('cantidad', 1))
            except:
                cantidad = 1

            # 🚨 LÓGICA DE ESCANEO DESDE MYSQL (UNIFICADA) 🚨
            serie_raw = request.form.get('series_code')
            series_a_registrar = []

            if serie_raw and upc_input:
                serie_raw_limpia = serie_raw.strip().upper()
                
                # 1. Traducimos usando el Rule Engine de MySQL (17 formatos cubiertos)
                series_a_registrar = parsear_qr_desde_mysql(serie_raw_limpia, cursor)

                # 🛡️ FILTRO ANTI-FANTASMAS: Destruye cualquier espacio en blanco o registro vacío
                series_a_registrar = [s.strip() for s in series_a_registrar if s and s.strip() != ""]

                # Por seguridad extrema: si MySQL devolvió vacío pero sí había texto, lo tomamos como único
                if not series_a_registrar and serie_raw_limpia:
                    series_a_registrar = [serie_raw_limpia]
                # 2. Freno de seguridad anti-congelamiento de servidor
                if len(series_a_registrar) > 500:
                    message = "❌ Error de Escaneo: Rango demasiado grande (más de 500). Se canceló por seguridad."
                    series_a_registrar = []

                cantidad_final = len(series_a_registrar)

                if cantidad_final > 0:
                    cursor.callproc('sp_info_caja_actual', [id_pedido_caja_actual])
                    info_caja = safe_fetch_one(cursor)
                    
                    total_esperado = info_caja['total_esperado']
                    actuales = info_caja['escaneados']
                    es_pallet_efectivo = es_pallet_nuevo if cat_raw else info_caja.get('es_pallet', 0)
                    modo_libre = info_caja.get('modo_libre', 0)
                    espacio_disponible = total_esperado - actuales
                    nombre_unidad = "Pallet" if es_pallet_efectivo == 1 else f"Caja #{caja_data['numero_caja']}"

                    # VALIDACIÓN DE PESO DINÁMICA
                    peso_total_futuro = 0.0
                    excede_peso = False
                    limite_peso = 800.0 if es_pallet_efectivo == 1 else 3500.0

                    if modo_libre == 1 and id_catalogo_caja:
                        try:
                            cursor.callproc('sp_peso_items_caja', [id_pedido_caja_actual])
                            peso_items = float(safe_fetch_one(cursor)['p_peso_items'])
                            cursor.callproc('sp_peso_caja_vacia', [id_catalogo_caja])
                            peso_vacia = float(safe_fetch_one(cursor)['p_peso_caja'])
                            cursor.callproc('sp_peso_producto', [upc_input])
                            peso_prod = float(safe_fetch_one(cursor)['p_peso_producto'])
                            peso_total_futuro = peso_items + peso_vacia + (peso_prod * cantidad_final)
                            if peso_total_futuro > limite_peso:
                                excede_peso = True
                        except Exception as e:
                            print(f"Error calculando peso: {e}")

                    if excede_peso:
                        message = f"❌ Error de Peso: Límite {limite_peso}kg excedido ({peso_total_futuro:.2f}kg)."
                    elif cantidad_final > espacio_disponible and modo_libre == 0:
                        message = f"Error: Solo quedan {espacio_disponible} espacios en {nombre_unidad}."
                    else:
                        cursor.callproc('sp_validar_UPC_cantidad_en_caja', [id_pedido_caja_actual, upc_input, cantidad_final])
                        res_val = safe_fetch_one(cursor)
                        
                        if res_val['resultado'] != 1:
                            message = f"Error: {res_val['mensaje']}"
                        else:
                            # --- 1. NUEVA PRE-VALIDACIÓN DE MÚLTIPLES DUPLICADOS ---
                            if series_a_registrar:
                                # La lista de series viaja como arreglo JSON (ya no se arma un IN dinámico)
                                series_existentes = [fila['series_code'] for fila in sp_todos(
                                    cursor, 'sp_buscar_series_existentes', [json.dumps(series_a_registrar)])]
                            else:
                                series_existentes = []

                            # --- 2. SI HAY DUPLICADOS, ARMAMOS EL MENSAJE Y DETENEMOS TODO ---
                            if series_existentes:
                                repetidas_str = ", ".join(series_existentes)
                                message = f"❌ Error: Las siguientes series ya están registradas: {repetidas_str}"
                            
                            # --- 3. SI ESTÁ LIMPIO, PROCEDEMOS A GUARDAR NORMALMENTE ---
                            else:
                                try:
                                    # REGISTRO DE SERIES EN BUCLE
                                    for index, serie_final in enumerate(series_a_registrar):
                                        if id_catalogo_caja and index == 0:
                                            cursor.callproc('sp_actualizar_catalogo_caja', [id_pedido_caja_actual, id_catalogo_caja, es_pallet_nuevo])
                                            for _r in cursor.stored_results(): _r.fetchall()

                                        cursor.callproc('sp_registrar_serie', [order_id, id_pedido_caja_actual, serie_final, upc_input, status_pos])
                                        for _r in cursor.stored_results(): _r.fetchall()
                                    
                                    conn.commit()
                                    
                                    # Validar cierres y faltantes
                                    cursor.callproc('sp_faltantes_pedido', [order_id])
                                    faltantes = safe_fetch_one(cursor)['faltantes']

                                    cursor.callproc('sp_gestionar_cajas_surtido', [order_id])
                                    conn.commit()
                                    
                                    cursor.callproc('sp_info_caja_actual', [id_pedido_caja_actual])
                                    info_final = safe_fetch_one(cursor)

                                    if faltantes <= 0 or (info_final and info_final['escaneados'] >= info_final['total_esperado']):
                                        cursor.callproc('sp_cerrar_caja', [id_pedido_caja_actual, id_catalogo_caja])
                                        cursor.callproc('sp_gestionar_cajas_surtido', [order_id])
                                        conn.commit()
                                        return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido1, print_pdf_id=id_pedido_caja_actual))
                                    
                                    # Lógica de cierre automático por peso (Modo Libre)
                                    elif modo_libre == 1 and ((es_pallet_efectivo == 0 and 3400.0 <= peso_total_futuro <= 3500.0) or (es_pallet_efectivo == 1 and 790.0 <= peso_total_futuro <= 800.0)):
                                        cursor.callproc('sp_cerrar_caja', [id_pedido_caja_actual, id_catalogo_caja])
                                        cursor.callproc('sp_info_ultimo_bulto', [order_id])
                                        info_b = safe_fetch_one(cursor)
                                        sig = int(info_b['numero_caja']) + 1 if info_b else 1
                                        cursor.callproc('sp_insertar_bulto_surtido', [order_id, int(info_b['orden_surtido']), info_b['id_caja_master'], None, sig, faltantes, 0.0, 0, 1, None])
                                        res_n = safe_fetch_one(cursor)
                                        if res_n:
                                            cursor.callproc('sp_ajustar_content_caja_libre', [id_pedido_caja_actual, res_n['id_bulto']])
                                        conn.commit()
                                        return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido1, print_pdf_id=id_pedido_caja_actual))

                                    message = f"✅ {cantidad_final} artículos registrados correctamente."
                                    upc_actual = ""

                                # AQUÍ ATRAPAMOS CUALQUIER OTRO ERROR (EL PARACAÍDAS)
                                except Exception as e:
                                    conn.rollback() # Deshacemos los cambios a medias
                                    error_str = str(e)
                                    if '1062' in error_str or 'duplicate' in error_str.lower():
                                        match = re.search(r"Duplicate entry '(.*?)'", error_str, re.IGNORECASE)
                                        if match:
                                            message = f"❌ Error: La serie '{match.group(1)}' ya fue registrada anteriormente."
                                        else:
                                            message = "❌ Error: Una de las series escaneadas ya existe en el sistema."
                                    else:
                                        message = f"❌ Error al registrar: {str(e)}"

        # ==========================================
        # 🟢 LÓGICA GET: CARGA DE DATOS PARA LA VISTA
        # ==========================================
        cursor.callproc('sp_obtener_info_pedido', [order_id])
        info_pedido = safe_fetch_one(cursor)

        # 🛡️ ESCUDO DE TIEMPO: Si el pedido no tiene hora de inicio, se la ponemos ahora mismo.
        if info_pedido and info_pedido.get('started_at') is None:
            operador_id = current_user.real_id
            orden_surtido_actual = info_pedido.get('orden_surtido')
            cursor.callproc('sp_actualizar_operador', [operador_id, orden_surtido_actual])
            conn.commit()
            cursor.callproc('sp_obtener_info_pedido', [order_id])
            info_pedido = safe_fetch_one(cursor)

        caja_data = obtener_caja_actual(order_id)
        cursor.callproc('sp_obtener_cajas_pendientes', [order_id])
        cajas_pendientes = safe_fetch_one(cursor)['pendientes']
        surtido_finalizado = (cajas_pendientes == 0)

        if not caja_data and not surtido_finalizado:
             return redirect(url_for('operador_pedidos.pedido_estado', orden_surtido=orden_surtido1))

        if surtido_finalizado and not caja_data:
            cursor.callproc('sp_obtener_siguiente_caja_cerrada', [order_id])
            caja_data = safe_fetch_one(cursor)

        if not caja_data:
            return redirect(url_for('operador_pedidos.pedido_estado', orden_surtido=orden_surtido1))

        # Recopilar toda la información para el template
        catalogo = obtener_catalogo_cajas() 
        cursor.callproc('sp_obtener_caja_detalle_completo', [caja_data['id']])
        caja_completa = safe_fetch_one(cursor)
        cursor.callproc('sp_info_caja_actual', [caja_data['id']])
        info_v = safe_fetch_one(cursor)
        cursor.callproc('sp_contar_incidencias_pedido', [order_id])
        no_surtidos = safe_fetch_one(cursor)['total']

        peso_vista = 0.0
        if info_v.get('modo_libre') == 1 and caja_data.get('id_catalogo_caja'):
            cursor.callproc('sp_peso_items_caja', [caja_data['id']])
            p_i = float(safe_fetch_one(cursor)['p_peso_items'])
            cursor.callproc('sp_peso_caja_vacia', [caja_data['id_catalogo_caja']])
            p_v = float(safe_fetch_one(cursor)['p_peso_caja'])
            peso_vista = p_i + p_v

        if info_v.get('modo_libre') == 1:
            cursor.callproc('sp_faltantes_pedido', [order_id])
            f_t = safe_fetch_one(cursor)['faltantes']
            cursor.callproc('sp_obtener_upc_libre', (order_id,))
            upcs_pedido = safe_fetch_all(cursor)
            
            cursor.callproc('sp_obtener_productos_para_cubicaje', [order_id])
            total_pedido = sum(p['amount'] for p in safe_fetch_all(cursor))
            info_v['total_esperado'] = total_pedido
            info_v['escaneados'] = total_pedido - f_t
        else:
            cursor.callproc('sp_productos_faltantes', [caja_data['id']])
            f_t = safe_fetch_one(cursor)['faltantes']
            cursor.callproc('sp_obtener_upc_pedido', [caja_data['id']])
            upcs_pedido = safe_fetch_all(cursor)

        cursor.callproc('sp_obtener_todos_registros', [order_id])
        registros = safe_fetch_all(cursor)
        
        # Validación de perfil (Express/General)
        area_op = str(sp_uno(cursor, 'sp_obtener_datos_operador', [current_user.real_id])['area_asignada']).strip().lower()
        es_express = (area_op == 'e-commerce')
        if area_op == 'ambas':
            cursor.callproc('sp_buscar_pedido_orden_surtido', [orden_surtido1])
            pedido_ambas = safe_fetch_one(cursor)
    
            if pedido_ambas:
                cli = str(pedido_ambas.get('cliente', '')).lower()
                num_cli = str(pedido_ambas.get('numero_cliente', '')).strip().lstrip('0')
        
                # Lista de clientes express configurable en .env (CLIENTES_EXPRESS)
                if (num_cli in numeros_clientes_express() or 
                    any(x in cli for x in ['amazon', 'mercado', 'shopify'])): 
                    es_express = True

        # 3. Calculamos matemáticamente los segundos que han pasado
        started_at_db = info_pedido.get('started_at') if info_pedido else None
        
        if started_at_db:
            started_at_str = started_at_db.isoformat()
            diferencia = datetime.now() - started_at_db
            elapsed_seconds = int(diferencia.total_seconds())
            if elapsed_seconds < 0: 
                elapsed_seconds = 0
        else:
            elapsed_seconds = 0
                
        status_pedido = info_pedido.get('status') if info_pedido else 'Pendiente'

        # --- NUEVA LÓGICA DE PERMISOS PARA CAJAS CERRADAS ---
        estado_reapertura = sp_uno(cursor, 'sp_estado_reapertura_caja', [order_id])
        tiene_solicitud_reapertura_pendiente = bool(estado_reapertura['solicitud_pendiente'])
        tiene_reapertura_aprobada = bool(estado_reapertura['reapertura_aprobada'])

        cajas_cerradas = []
        if tiene_reapertura_aprobada:
            # Reemplazamos 'total_esperado' por una subconsulta que cuenta los registros reales
            # Cantidad actual = registros reales surtidos en cada caja
            cajas_cerradas = sp_todos(cursor, 'sp_listar_cajas_cerradas_pedido', [order_id])

        return render_template(
            "operadores/agregarSerie.html",
            message=message, order_id=order_id, upc=upc_actual, orden_surtido1=orden_surtido1,
            caja=caja_completa, catalogo=catalogo, total=info_v['total_esperado'],
            escaneados=info_v['escaneados'], faltantes_total=f_t, surtido_finalizado=surtido_finalizado,
            no_surtidos=no_surtidos, 
            registros=registros, # <--- Enviamos TODOS los registros aquí (una sola vez)
            upcs_pedido=upcs_pedido, # <--- Una sola vez
            es_pallet=info_v.get('es_pallet', 0), modo_libre=info_v.get('modo_libre', 0),
            peso_caja_libre=peso_vista, print_pdf_id=print_pdf_id,
            es_express=es_express, es_general=(not es_express), 
            started_at=started_at_str,
            elapsed_seconds=elapsed_seconds,
            status_pedido=status_pedido,
            tiempo_perdido=info_pedido.get('tiempo_pausado_segundos', 0),
            tiene_solicitud_reapertura_pendiente=tiene_solicitud_reapertura_pendiente,
            tiene_reapertura_aprobada=tiene_reapertura_aprobada,
            cajas_cerradas=cajas_cerradas
        )

    except Exception as e:
        if conn: conn.rollback()
        current_app.logger.error(f"Error en surtido: {e}")
        flash(f"Error crítico en el proceso: {str(e)}", "danger")
        if order_id:
            return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido1))
        return redirect(url_for('operador.operador_menu'))

    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except: pass
        if cursor:
            try:
                cursor.close()
            except: pass
        if conn: 
            try:
                conn.close()
            except: pass
            
# Ruta para gestionar la configuración de cajas y el algoritmo de cubicaje
@operador.route('/api/configurar_cajas/<int:order_id>', methods=['GET', 'POST'])
@login_required
def configurar_cajas(order_id):
    conn = None
    cursor = None
    orden_surtido = request.values.get('orden_surtido')
    started_at_str = None # 💡 1. Nace desde el inicio para que no marque error

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        cursor.callproc('sp_obtener_info_pedido', [order_id])
        info_pedido = safe_fetch_one(cursor)

        tipo_envio_recomendado = info_pedido['tipo_envio'] if info_pedido else 'cajas'
        tipo_envio_seleccionado = request.values.get('tipo_envio_override') or 'modo_libre'

        try:
            operador_id = current_user.real_id
            cursor.callproc('sp_actualizar_operador', [operador_id, orden_surtido])
            conn.commit()
            
            # 💡 2. Como sp_actualizar_operador acaba de crear la hora de inicio en la BD, 
            # volvemos a consultar el pedido para tener esa hora fresca.
            cursor.callproc('sp_obtener_info_pedido', [order_id])
            info_pedido = safe_fetch_one(cursor)
            
        except Exception as e:
            print(f"Error al registrar inicio de surtido: {e}")

        # 💡 3. Extraemos la hora AFUERA del POST para que sirva al cargar la página
        if info_pedido and info_pedido.get('started_at'):
            started_at_str = info_pedido['started_at'].isoformat()

        cursor.callproc('sp_obtener_productos_para_cubicaje', [order_id])
        productos_db = []
        for r in cursor.stored_results():
            productos_db = r.fetchall()

        def limpiar_valor(texto):
            if texto is None: return 0.0
            valor_limpio = re.sub(r'[^0-9.]', '', str(texto))
            try: return float(valor_limpio) if valor_limpio else 0.0
            except: return 0.0

        piezas_pendientes = []
        for p in productos_db:
            vol = (limpiar_valor(p['medida_largo_producto']) * limpiar_valor(p['medida_ancho_producto']) * limpiar_valor(p['medida_alto_producto']))
            peso = float(p['peso_producto']) if p['peso_producto'] else 0.0
            for _ in range(p['amount']):
                piezas_pendientes.append({
                    'id_content': p['id'], 'volumen': vol, 'peso': peso, 
                    'upc': p['upc'], 'nombre': p['name_product'], 'sku': p['sku']
                })

        catalogo_empaque = []
        PESO_MAXIMO_PERMITIDO = 3500.0

        if tipo_envio_recomendado == 'pallet_solo':
            cursor.callproc('sp_obtener_catalogo_pallets_volumen')
            catalogo_empaque = safe_fetch_all(cursor)
            if catalogo_empaque:
                PESO_MAXIMO_PERMITIDO = float(catalogo_empaque[0]['capacidad_peso_kg'])
        else:
            cursor.callproc('sp_obtener_catalogo_cajas_volumen')
            catalogo_empaque = safe_fetch_all(cursor)
            if len(piezas_pendientes) > 1:
                catalogo_empaque = [c for c in catalogo_empaque if 'bolsa' not in c['nombre_caja'].lower()]

        plan_empaque = []
        temp_piezas = piezas_pendientes.copy()

        while temp_piezas:
            contenedor_obj = catalogo_empaque[0] 
            vol_max_util = (contenedor_obj['largo'] * contenedor_obj['ancho'] * contenedor_obj['alto']) * 0.90
            
            pieza_inicial = temp_piezas.pop(0)
            vol_acumulado = pieza_inicial['volumen']
            peso_acumulado = pieza_inicial['peso']
            grupo_actual = [pieza_inicial]
            
            restantes = []
            for p in temp_piezas:
                cabe_vol = (vol_acumulado + p['volumen']) <= vol_max_util
                cabe_peso = (peso_acumulado + p['peso']) <= PESO_MAXIMO_PERMITIDO
                if cabe_vol and cabe_peso:
                    vol_acumulado += p['volumen']
                    peso_acumulado += p['peso']
                    grupo_actual.append(p)
                else:
                    restantes.append(p)
            
            temp_piezas = restantes
            contenedor_final = contenedor_obj
            for c_peq in reversed(catalogo_empaque): 
                vol_cap = (c_peq['largo'] * c_peq['ancho'] * c_peq['alto']) * 0.90
                peso_cap = float(c_peq.get('capacidad_peso_kg', 25.0))
                if vol_cap >= vol_acumulado and peso_cap >= peso_acumulado:
                    contenedor_final = c_peq
                    break
            
            plan_empaque.append({
                'caja': contenedor_final, 
                'piezas': grupo_actual,
                'peso_piezas': peso_acumulado,
                'es_pallet': True if tipo_envio_recomendado == 'pallet_solo' else False
            })

        if request.method == 'POST':
            orden_form = request.form.get('orden_surtido')
            tipo_envio_final = request.form.get('tipo_envio_override') or tipo_envio_seleccionado
            
            cursor.callproc('sp_crear_master_box', [order_id, f"Plan {tipo_envio_final} orden {orden_form}"])
            master_id = safe_fetch_one(cursor)['last_id']

            if tipo_envio_final == 'modo_libre':
                total_piezas_pedido = sum(p['amount'] for p in productos_db)
                cursor.callproc('sp_insertar_bulto_surtido', [order_id, orden_form, master_id, None, 1, total_piezas_pedido, 0.0, 0, 1, None])
                id_bulto_fisico = safe_fetch_one(cursor)['id_bulto']
                cursor.callproc('sp_vincular_todas_las_filas_modo_libre', [id_bulto_fisico, master_id, order_id])
            else:
                id_pallet_padre = None
                if tipo_envio_recomendado == 'cajas_pallet':
                    cursor.callproc('sp_obtener_pallet_por_defecto')
                    pal = safe_fetch_one(cursor)
                    if pal:
                        numero_progresivo = len(plan_empaque) + 1
                        cursor.callproc('sp_insertar_bulto_surtido', [order_id, orden_form, master_id, pal['id'], numero_progresivo, 0, pal['peso_vacio'], 1, 0, None])
                        id_pallet_padre = safe_fetch_one(cursor)['id_bulto']
                        sp_todos(cursor, 'sp_cerrar_caja_surtido', [id_pallet_padre, 0, 0])

                cursor.callproc('sp_borrar_content_por_order', [order_id])

                for i, bulto in enumerate(plan_empaque):
                    c_id = bulto['caja']['id']
                    peso_v = float(bulto['caja']['peso_vacia'])
                    peso_tot = bulto['peso_piezas'] + peso_v
                    flag_pallet = 1 if bulto.get('es_pallet') else 0

                    cursor.callproc('sp_insertar_bulto_surtido', [order_id, orden_form, master_id, c_id, i+1, len(bulto['piezas']), peso_tot, flag_pallet, 0, None])
                    id_bulto_fisico = safe_fetch_one(cursor)['id_bulto']

                    if id_pallet_padre:
                        cursor.callproc('sp_actualizar_parent_bulto', [id_pallet_padre, id_bulto_fisico])

                    upc_group = {}
                    for pieza in bulto['piezas']:
                        upc = pieza['upc']
                        if upc not in upc_group:
                            upc_group[upc] = {'sku': pieza['sku'], 'nombre': pieza['nombre'], 'cantidad': 0}
                        upc_group[upc]['cantidad'] += 1
                        
                    for upc, info in upc_group.items():
                        cursor.callproc('sp_insertar_content_bulto', [orden_form, master_id, order_id, info['sku'], upc, info['nombre'], info['cantidad'], id_bulto_fisico])
            
            conn.commit()
            return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_form, upc=''))

        # 💡 4. Ahora sí se envía correctamente al template en el método GET
        return render_template("operadores/configurarCajas.html", 
                               order_id=order_id, 
                               orden_surtido=orden_surtido, 
                               plan=plan_empaque, 
                               tipo_envio_seleccionado=tipo_envio_seleccionado,
                               tipo_envio_recomendado=tipo_envio_recomendado,
                               started_at=started_at_str)

    except Exception as e:
        if conn: conn.rollback()
        current_app.logger.error(f"Error en configurar_cajas: {e}")
        return f"Error crítico: {str(e)}"
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
            except: pass
        if cursor: cursor.close()
        if conn: conn.close()

# Ruta para que el operador cierre un bulto manualmente en el "Modo Libre"
@operador.route('/api/siguiente_bulto_libre', methods=['POST'])
@login_required
def siguiente_bulto_libre():
    def safe_int(val, default=None):
        if val in [None, 'None', '', 'null']: return default
        try: return int(val)
        except: return default

    conn = None
    cursor = None
    order_id = safe_int(request.form.get('order_id'))
    # 1. Tomamos la orden directamente del formulario por seguridad
    orden_surtido_real = safe_int(request.form.get('orden_surtido')) 

    try:
        id_pedido_caja_actual = safe_int(request.form.get('id_pedido_caja'))
        cat_raw = request.form.get('id_catalogo_caja')
        if cat_raw and '-' in str(cat_raw):
            id_catalogo_caja = int(str(cat_raw).split('-')[1])
        else:
            id_catalogo_caja = safe_int(cat_raw)
        
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        
        cursor.callproc('sp_info_caja_actual', [id_pedido_caja_actual])
        info_caja_actual = safe_fetch_one(cursor)
        id_padre = info_caja_actual.get('id_caja_padre') if info_caja_actual else None
        
        # 2. Rescatamos el master id de la caja actual para no perder el vínculo
        id_master = safe_int(info_caja_actual.get('id_caja_master')) if info_caja_actual else None

        cursor.callproc('sp_cerrar_caja', [id_pedido_caja_actual, id_catalogo_caja])
        
        # 3. Al abrir un bulto vacío, le asignamos el siguiente número de CAJA (0) de forma temporal
        cursor.callproc('sp_obtener_ultima_caja', [order_id, 0])
        info = safe_fetch_one(cursor)
        
        siguiente_numero = safe_int(info['numero_caja'], 0) + 1 if info else 1
        
        cursor.callproc('sp_faltantes_pedido', (order_id,))
        res_faltantes = safe_fetch_one(cursor)
        faltantes = safe_int(res_faltantes['faltantes'], 0) if res_faltantes else 0
        
        if faltantes > 0:
            if id_padre:
                # RETORNO AL PALLET
                cursor.callproc('sp_ajustar_content_caja_libre', [id_pedido_caja_actual, id_padre])
            else:
                # AQUÍ ESTÁN LOS 10 PARÁMETROS 
                cursor.callproc('sp_insertar_bulto_surtido', [order_id, orden_surtido_real, id_master, None, siguiente_numero, faltantes, 0.0, 0, 1, None])
                res_bulto = safe_fetch_one(cursor)
                if res_bulto:
                    id_bulto_nuevo = res_bulto['id_bulto']
                    cursor.callproc('sp_ajustar_content_caja_libre', [id_pedido_caja_actual, id_bulto_nuevo])
            
        conn.commit()
        return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido_real, print_pdf_id=id_pedido_caja_actual))
        
    except Exception as e:
        if conn: conn.rollback()
        current_app.logger.error(f"Error en cierre de caja: {str(e)}")
        return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido_real))
        
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
            except: pass
        if cursor: cursor.close()
        if conn: conn.close()

# Ruta para subir evidencias (imágenes) antes de pesar la master box
@operador.route('/operador/subir_evidencia', methods=['GET', 'POST'])
@login_required
def subir_evidencia():
    order_id = request.values.get('order_id')
    orden_surtido = request.values.get('orden_surtido')
    
    # 1. Declarar variables de conexión al inicio
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # Si no viene la orden, la buscamos (Usando la conexión protegida)
        if (not orden_surtido or orden_surtido == 'None') and order_id:
            cursor.callproc('sp_admin_ver_pedido_detalle', [order_id])
            pedido_info = safe_fetch_one(cursor)
            if pedido_info: 
                orden_surtido = pedido_info['orden_surtido']

        carpeta_order = os.path.join(UPLOAD_FOLDER, f'order_{order_id}', 'antes_peso')
        os.makedirs(carpeta_order, exist_ok=True)

        # --- PROCESO DE GUARDADO (POST) ---
        if request.method == "POST":
            files = request.files.getlist('fotos')
            operador_id = current_user.real_id 

            for file in files:
                if file and allowed_file(file.filename):
                    extension = file.filename.rsplit('.', 1)[1].lower()
                    nombre_unico = f"{datetime.now().strftime('%Y%m%d_%H%M%S_%f')}.{extension}"
                    ruta = os.path.join(carpeta_order, secure_filename(nombre_unico))
                    
                    # Guardamos físicamente
                    procesar_y_guardar_imagen(file, ruta)
                    
                    # Registramos en BD
                    cursor.callproc('sp_insertar_evidencia', (order_id, ruta, 'ANTES_PESO', operador_id))

            conn.commit()
            flash('Evidencias guardadas', 'success')
            return redirect(url_for('operador.subir_evidencia', order_id=order_id, orden_surtido=orden_surtido))

        # --- CARGA DE VISTA (GET) ---
        evidencias_subidas = os.path.exists(carpeta_order) and any(
            f.lower().endswith(('jpg','jpeg','png')) for f in os.listdir(carpeta_order)
        )

        datos_reloj = obtener_datos_cronometro(cursor, order_id)

        # Consultamos las fotos que ya se tomaron de "ANTES"
        fotos_previas = sp_todos(cursor, 'sp_listar_evidencias_pedido', [order_id, 'ANTES_PESO', None])

        # Enviamos todas las variables de tiempo al HTML de Evidencias
        return render_template(
            'operadores/subirEvidencia.html', 
            order_id=order_id, 
            orden_surtido1=orden_surtido, 
            evidencias_subidas=evidencias_subidas,
            fotos_previas=fotos_previas,
            **datos_reloj
        )

    except Exception as e:
        if conn: 
            conn.rollback()
        current_app.logger.error(f"Error al subir evidencias (Orden {order_id}): {e}")
        flash(f"Error al procesar las imágenes: {str(e)}", "danger")
        return redirect(url_for('operador.operador_menu'))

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

# Ruta para subir evidencias (imágenes) después de pesar la master box
@operador.route('/operador/subir_evidencia_despues', methods=['GET', 'POST'])
@login_required
def subir_evidencia_despues():
    order_id = request.values.get('order_id')
    
    # 1. Declarar variables de conexión al inicio
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # Carpeta específica para evidencias posteriores al pesaje
        carpeta_order = os.path.join(UPLOAD_FOLDER, f'order_{order_id}', 'despues_peso')
        os.makedirs(carpeta_order, exist_ok=True)

        # --- PROCESO DE GUARDADO (POST) ---
        if request.method == "POST":
            files = request.files.getlist('fotos')
            operador_id = current_user.real_id 
            
            for file in files:
                if file and allowed_file(file.filename):
                    extension = file.filename.rsplit('.', 1)[1].lower()
                    nombre = f"{datetime.now().strftime('%Y%m%d_%H%M%S_%f')}.{extension}"
                    ruta = os.path.join(carpeta_order, secure_filename(nombre))
                    
                    # Guardar archivo físico
                    procesar_y_guardar_imagen(file, ruta)

                    # Registrar en BD con el tipo DESPUES_PESO
                    cursor.callproc('sp_insertar_evidencia', (order_id, ruta, 'DESPUES_PESO', operador_id))

            conn.commit()
            flash('Evidencias posteriores guardadas correctamente', 'success')
            return redirect(url_for('operador.subir_evidencia_despues', order_id=order_id))

        # --- CARGA DE VISTA (GET) ---
        # Verificar si ya existen archivos para habilitar el botón "Finalizar"
        evidencias_subidas = os.path.exists(carpeta_order) and any(
            f.lower().endswith(('jpg','jpeg','png')) for f in os.listdir(carpeta_order)
        )

        # Consultamos las fotos que ya se tomaron de "DESPUES"
        fotos_previas = sp_todos(cursor, 'sp_listar_evidencias_pedido', [order_id, 'DESPUES_PESO', None])

        return render_template(
            'operadores/subirEvidenciaDespues.html', 
            order_id=order_id, 
            evidencias_subidas=evidencias_subidas,
            fotos_previas=fotos_previas
        )

    except Exception as e:
        # Si algo falla durante el guardado, deshacemos registros en BD
        if conn:
            conn.rollback()
        current_app.logger.error(f"Error en evidencias posteriores (Orden {order_id}): {e}")
        flash(f"Error al procesar las imágenes finales: {str(e)}", "danger")
        return redirect(url_for('operador.operador_menu'))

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

@operador.route("/api/validar_master_box", methods=['GET', 'POST'])
@login_required
def validar_master_box_html():
    error = None
    exito = None
    order_id = request.values.get('order_id')
    cajas_a_validar = []

    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        datos_reloj = obtener_datos_cronometro(cursor, order_id)

        # --- A. TRAER LAS CAJAS DE LA ORDEN Y ARMAR EL MAPEO id -> {numero, es_pallet} ---
        # Se hace ANTES de procesar el POST porque el mensaje de error necesita
        # mostrar el número visible Y el tipo (Pallet/Caja), ya que el número
        # visible se repite entre pallets y cajas (ej. existe "Pallet #1" y
        # "Caja #1" al mismo tiempo, así que decir solo "unidad 1" es ambiguo).
        cursor.callproc('sp_obtener_todas_cajas_pedido', [order_id])
        cajas_crudas = safe_fetch_all(cursor)

        mapa_caja_info = {}
        for c in cajas_crudas:
            cid = c['id']
            cursor.callproc('sp_info_caja_actual', [cid])
            info_caja = safe_fetch_one(cursor)
            es_pallet = info_caja.get('es_pallet', 0) if info_caja else 0

            mapa_caja_info[cid] = {
                'numero': c.get('numero_caja', cid),
                'es_pallet': es_pallet
            }

        def etiqueta_unidad(id_caja):
            info = mapa_caja_info.get(int(id_caja))
            if not info:
                return f"unidad {id_caja}"
            tipo = "Pallet" if info['es_pallet'] == 1 else "Caja"
            return f"{tipo} #{info['numero']}"

        # --- B. PROCESO DE VALIDACIÓN MASIVA (POST) ---
        if request.method == 'POST':
            ids_cajas = request.form.getlist('id_pedido_caja[]')
            pesos_reales = request.form.getlist('peso_real[]')

            todas_validas = True
            unidades_con_error = []

            for id_caja, peso_real in zip(ids_cajas, pesos_reales):
                if not peso_real:
                    continue # Saltar si dejaron el campo vacío

                cursor.callproc('sp_validar_peso_caja_individual', [int(id_caja), float(peso_real)])
                resultado = safe_fetch_one(cursor)

                if resultado and resultado['resultado'] == 'OK':
                    cursor.callproc('sp_cambiar_estado_a_validada', [int(id_caja)])
                else:
                    todas_validas = False
                    unidades_con_error.append(etiqueta_unidad(id_caja))
                    # Ya NO se detiene aquí: sigue revisando el resto de las
                    # cajas para poder reportar TODOS los errores de una vez.

            if todas_validas and not unidades_con_error:
                conn.commit()
                exito = "Todas las unidades ingresadas fueron validadas exitosamente."
            else:
                conn.rollback()
                if len(unidades_con_error) == 1:
                    error = f"El peso ingresado para {unidades_con_error[0]} no coincide con el teórico."
                else:
                    lista = ", ".join(unidades_con_error)
                    error = f"El peso ingresado no coincide con el teórico para: {lista}."

        # --- C. OBTENER PESOS TEÓRICOS DE LAS CAJAS QUE FALTAN (GET/Render) ---
        # Reutiliza cajas_crudas y mapa_caja_info ya obtenidos arriba, sin
        # volver a consultar sp_info_caja_actual una segunda vez.
        for caja in cajas_crudas:
            id_caja = caja['id']
            es_pallet = mapa_caja_info.get(id_caja, {}).get('es_pallet', 0)

            cursor.callproc('sp_obtener_caja_detalle_completo', [id_caja])
            detalle_caja = safe_fetch_one(cursor)

            peso_esperado = 0.0
            if detalle_caja:
                cursor.callproc('sp_peso_items_caja', [id_caja])
                peso_items = float(safe_fetch_one(cursor)['p_peso_items'])

                id_catalogo = detalle_caja.get('id_catalogo_caja')
                peso_vacia = 0.0
                if id_catalogo:
                    cursor.callproc('sp_peso_caja_vacia', [id_catalogo])
                    peso_vacia = float(safe_fetch_one(cursor)['p_peso_caja'])

                peso_esperado = peso_items + peso_vacia

            cajas_a_validar.append({
                'id': id_caja,
                'es_pallet': es_pallet,
                'numero_caja': caja.get('numero_caja', id_caja),
                'peso_esperado': peso_esperado
            })

    except Exception as e:
        if conn: conn.rollback()
        error = f"Error en el pesaje: {str(e)}"
        print(f"Error técnico: {e}")

    finally:
        # Limpieza de cursores (mantienes tu lógica original aquí)
        if cursor:
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn:
            try: conn.close()
            except: pass

    return render_template(
        "operadores/validacionMasterbox.html",
        order_id=order_id,
        cajas=cajas_a_validar,
        error=error,
        exito=exito,
        **datos_reloj
    )
@operador.route('/api/solicitar_reapertura', methods=['POST'])
@login_required
def solicitar_reapertura():
    order_id = request.form.get('order_id')
    orden_surtido = request.form.get('orden_surtido')
    motivo = "Solicita permiso para ingresar artículos a una caja/tarima cerrada."
    operador_id = current_user.real_id
    
    conn = conectar_db()
    cursor = conn.cursor()
    try:
        cursor.callproc('sp_solicitar_reapertura', [order_id, operador_id, motivo])
        conn.commit()
        flash('Solicitud de reapertura enviada al administrador.', 'info')
    except Exception as e:
        if conn: conn.rollback()
        flash(f'Error al solicitar permiso: {e}', 'danger')
    finally:
        if cursor: cursor.close()
        if conn: conn.close()
        
    return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido))


@operador.route('/api/ejecutar_reapertura', methods=['POST'])
@login_required
def ejecutar_reapertura():
    order_id = request.form.get('order_id')
    orden_surtido = request.form.get('orden_surtido')
    id_pedido_caja_actual = request.form.get('id_pedido_caja')
    upc_input = request.form.get('upc')
    
    # Atrapa la serie ya sea del input individual o del textarea granel
    serie_raw = request.form.get('series_code_single') or request.form.get('series_code_multiple')
    status_pos = 1 # Estatus "Surtido" por defecto

    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    try:
        # 1. Parsear y limpiar los datos escaneados (Usa tu función principal)
        serie_raw_limpia = serie_raw.strip().upper() if serie_raw else ""
        series_a_registrar = parsear_qr_desde_mysql(serie_raw_limpia, cursor)
        series_a_registrar = [s.strip() for s in series_a_registrar if s and s.strip() != ""]
        
        if not series_a_registrar and serie_raw_limpia:
            series_a_registrar = [serie_raw_limpia]
        
        cantidad_final = len(series_a_registrar)

        if cantidad_final > 0:
            # 2. MAGIA: El SP aumenta la capacidad de la caja basándose en lo que disparó la pistola
            cursor.callproc('sp_ejecutar_reapertura', [order_id, id_pedido_caja_actual, cantidad_final])
            
            # 3. 🚨 OMITIMOS sp_validar_UPC_cantidad_en_caja 🚨
            # Al ser un rescate de emergencia, forzamos la entrada y confiamos en el operador.

            # 4. Validar duplicados exactos (¡Esto sí es vital!)
            series_existentes = [fila['series_code'] for fila in sp_todos(
                cursor, 'sp_buscar_series_existentes', [json.dumps(series_a_registrar)])]

            if series_existentes:
                repetidas_str = ", ".join(series_existentes)
                flash(f"❌ Error: Las siguientes series ya estaban registradas: {repetidas_str}", 'danger')
                
                # RESCATE ANTI-BUGS: Si falló por serie duplicada, deshacemos manualmente la apertura 
                # (Por si el conn.rollback() no funciona debido al autocommit)
                sp_todos(cursor, 'sp_cerrar_caja_surtido', [id_pedido_caja_actual, cantidad_final, 0])
                conn.commit()
            else:
                # 5. Insertar cada serie limpia
                for serie_final in series_a_registrar:
                    cursor.callproc('sp_registrar_serie', [order_id, id_pedido_caja_actual, serie_final, upc_input, status_pos])
                    for _r in cursor.stored_results(): _r.fetchall()
                
                # 6. Volver a cerrar la caja (guardando la fecha de cierre)
                sp_todos(cursor, 'sp_cerrar_caja_surtido', [id_pedido_caja_actual, 0, 1])

                # 7. Limpiamos bultos vacíos tras el resurtido 
                cursor.callproc('sp_gestionar_cajas_surtido', [order_id])
                
                # EL ÚNICO COMMIT DE LA OPERACIÓN EXITOSA
                conn.commit()
                flash(f'✅ ¡Resurtido Express exitoso! {cantidad_final} artículos ingresados a la unidad cerrada.', 'success')
        else:
            flash("No se detectaron series válidas con la pistola.", "warning")
        
    except Exception as e:
        if conn: conn.rollback()
        flash(f'Error en el escáner de emergencia: {e}', 'danger')
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: conn.close()
        
    return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido))