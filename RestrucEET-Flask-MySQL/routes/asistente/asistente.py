"""
Asistente de ayuda con IA para operadores, choferes y administradores.

- POST /asistente/api/preguntar : recibe la pregunta y responde usando el motor (Claude + herramientas).
- GET  /asistente/api/estado    : configuración que necesita el widget (sugerencias por rol).
- GET  /admin/asistente         : bitácora de preguntas para detectar dudas frecuentes del equipo.

El widget de chat se agrega automáticamente a las pantallas de /admin, /operador y /chofer
(ver inyectar_widget), sin tener que editar cada plantilla.
"""
import os
import time

from flask import Blueprint, current_app, jsonify, render_template, request, url_for, redirect
from flask_login import current_user, login_required

from db.db import conectar_db, obtener_sucursal_admin, sp_todos, sp_uno
from routes.asistente import motor
from routes.extensions import cache

asistente_bp = Blueprint("asistente", __name__)

LIMITE_POR_MINUTO = 8

SUGERENCIAS = {
    "operador": ["¿Cómo surto un pedido nuevo?",
                 "¿Por qué no puedo surtir un pedido?",
                 "¿Qué hago si una serie sale duplicada?",
                 "¿Cómo meto una pieza en una caja que ya se cerró?"],
    "chofer": ["¿Cómo finalizo una entrega?",
               "¿Qué hago si hubo una incidencia en la entrega?",
               "No me aparece la orden, ¿qué hago?"],
    "admin": ["¿Cómo autorizo una reapertura de caja?",
              "¿Cuál es la diferencia entre Resurtir y Cierre Parcial?",
              "¿Cómo asigno una ruta local con chofer?",
              "Dame un resumen de la operación de mi sucursal"],
}

# Pantallas que no llevan widget: PDFs, etiquetas, ventanas de impresión y archivos.
RUTAS_SIN_WIDGET = ("imprimir", "generarPDF", "qr_completo", "reimprimir", "packing_slip", "ver_pdf",
                    "uploads", "ver_foto", "ver_evidencia", "evidencia/")


def asistente_configurado():
    return bool(os.getenv("ANTHROPIC_API_KEY"))


def crear_cliente():
    """Cliente de la API de Claude. Se separa en una función para reemplazarlo en las pruebas."""
    import anthropic
    return anthropic.Anthropic(api_key=os.getenv("ANTHROPIC_API_KEY"), max_retries=2, timeout=45)


def construir_contexto(cursor):
    nombre = f"{current_user.nombre} {current_user.apellido}".strip()
    if current_user.role == "admin":
        return motor.ContextoUsuario(
            tipo_usuario="admin", usuario_id=int(current_user.real_id), nombre=nombre, rol="admin",
            sub_rol=getattr(current_user, "sub_rol", "General") or "General",
            sucursal=obtener_sucursal_admin(cursor, current_user.real_id))
    datos = sp_uno(cursor, "sp_obtener_datos_operador", [current_user.real_id]) or {}
    es_chofer = (datos.get("tipo_empleado") or "").strip().lower() == "chofer"
    return motor.ContextoUsuario(
        tipo_usuario="operador", usuario_id=int(current_user.real_id), nombre=nombre,
        rol="chofer" if es_chofer else "operador",
        area=datos.get("area_asignada") or "Ambas",
        sucursal=datos.get("sucursal") or "Guadalajara")


def excede_limite(usuario_id):
    """Máximo LIMITE_POR_MINUTO preguntas por usuario en una ventana de 60 s."""
    llave = f"asistente:limite:{usuario_id}"
    ahora = time.time()
    recientes = [t for t in (cache.get(llave) or []) if ahora - t < 60]
    if len(recientes) >= LIMITE_POR_MINUTO:
        return True
    recientes.append(ahora)
    cache.set(llave, recientes, timeout=60)
    return False


def _rol_actual():
    if current_user.role == "admin":
        return "admin"
    conn = conectar_db()
    if conn is None:
        return "operador"
    try:
        cur = conn.cursor(dictionary=True)
        datos = sp_uno(cur, "sp_obtener_datos_operador", [current_user.real_id]) or {}
        return "chofer" if (datos.get("tipo_empleado") or "").strip().lower() == "chofer" else "operador"
    finally:
        conn.close()


@asistente_bp.route("/asistente/api/estado")
@login_required
def estado():
    rol = _rol_actual()
    return jsonify({"configurado": asistente_configurado(), "rol": rol,
                    "nombre": current_user.nombre, "sugerencias": SUGERENCIAS[rol]})


@asistente_bp.route("/asistente/api/preguntar", methods=["POST"])
@login_required
def preguntar():
    if not asistente_configurado():
        return jsonify({"error": "El asistente no está configurado. Pide a Sistemas que agregue la clave "
                                 "ANTHROPIC_API_KEY en el .env."}), 503

    datos = request.get_json(silent=True) or {}
    mensaje = str(datos.get("mensaje") or "").strip()
    if not mensaje:
        return jsonify({"error": "Escribe tu pregunta."}), 400
    if len(mensaje) > motor.MAX_CARACTERES_MENSAJE:
        return jsonify({"error": f"La pregunta es muy larga (máximo {motor.MAX_CARACTERES_MENSAJE} caracteres)."}), 400
    if excede_limite(current_user.id):
        return jsonify({"error": "Hiciste muchas preguntas seguidas. Espera un minuto e intenta de nuevo."}), 429

    pagina = str(datos.get("pagina") or "")[:255]
    conn = conectar_db()
    if conn is None:
        return jsonify({"error": "No hay conexión con la base de datos."}), 503
    cursor = conn.cursor(dictionary=True)
    ctx = None
    try:
        ctx = construir_contexto(cursor)
        respuesta = motor.responder(crear_cliente(), ctx, mensaje, datos.get("historial"), pagina, cursor)
        _registrar(cursor, ctx, pagina, mensaje, respuesta, exito=1)
        conn.commit()
        return jsonify({"respuesta": respuesta.texto or "No tengo una respuesta para eso. Intenta preguntarlo de otra forma.",
                        "herramientas": respuesta.herramientas})
    except Exception as e:  # errores de red/API o de base de datos
        current_app.logger.error(f"Asistente: error al responder: {e}")
        conn.rollback()
        if ctx is not None:
            try:
                _registrar(cursor, ctx, pagina, mensaje, motor.Respuesta(texto=""), exito=0)
                conn.commit()
            except Exception:
                conn.rollback()
        return jsonify({"error": "El asistente no está disponible en este momento. Intenta de nuevo en unos minutos."}), 502
    finally:
        cursor.close()
        conn.close()


def _registrar(cursor, ctx, pagina, mensaje, respuesta, exito):
    rol = ctx.rol if ctx.rol != "admin" else f"admin {ctx.sub_rol}".strip()
    sp_todos(cursor, "sp_asistente_registrar_consulta", [
        ctx.tipo_usuario, ctx.usuario_id, rol, pagina, mensaje,
        ",".join(respuesta.herramientas)[:255] or None,
        respuesta.tokens_entrada, respuesta.tokens_salida, exito])


@asistente_bp.route("/admin/asistente")
@login_required
def bitacora():
    if current_user.role != "admin":
        return redirect(url_for("operador.operador_menu"))
    conn = conectar_db()
    try:
        cursor = conn.cursor(dictionary=True)
        consultas = sp_todos(cursor, "sp_asistente_listar_consultas", [200])
    finally:
        conn.close()
    return render_template("asistente/bitacora.html", consultas=consultas,
                           configurado=asistente_configurado())


# --------------------------------------------------------------------------- widget
def inyectar_widget(respuesta):
    """after_request: agrega el CSS y el JS del widget a las páginas HTML de las secciones internas."""
    try:
        if (respuesta.status_code != 200 or respuesta.mimetype != "text/html"
                or respuesta.direct_passthrough or respuesta.is_streamed
                or not asistente_configurado() or not current_user.is_authenticated):
            return respuesta
        ruta = request.path
        if not ruta.startswith(("/admin", "/operador", "/chofer")):
            return respuesta
        if any(marca in ruta for marca in RUTAS_SIN_WIDGET):
            return respuesta
        html = respuesta.get_data(as_text=True)
        cierre = html.rfind("</body>")
        if cierre == -1 or "asistente.js" in html:
            return respuesta
        fragmento = (
            f'<link rel="stylesheet" href="{url_for("static", filename="css/asistente/asistente.css")}">'
            f'<script src="{url_for("static", filename="js/asistente/asistente.js")}" defer></script>')
        respuesta.set_data(html[:cierre] + fragmento + html[cierre:])
    except Exception as e:  # el widget nunca debe romper una página
        current_app.logger.warning(f"Asistente: no se pudo agregar el widget: {e}")
    return respuesta
