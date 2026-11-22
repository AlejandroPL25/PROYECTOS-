import os

from flask import Blueprint, current_app, render_template, redirect, url_for, flash, send_from_directory
from flask_login import login_required, current_user
from db.db import conectar_db

ecommerce = Blueprint('ecommerce', __name__, url_prefix='/admin')


@ecommerce.route('/ecommerce', methods=['GET'])
@login_required
def Ecommerce_pedidos():
    if (current_user.sub_rol or '').strip().lower() != 'ecommerce':
        flash("No tienes permisos para ver el panel de ecommerce.", "danger")
        return redirect(url_for('admin_bp.admin_menu'))

    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)   # <-- FALTABA: necesario para pedido.id, pedido.cliente...
    pedidos = []                            # <-- FALTABA: default por si falla el SP
    try:
        cursor.callproc('sp_obtener_pedidos_ecommerce')
        for r in cursor.stored_results():
            pedidos = r.fetchall()
    except Exception as e:
        print(f"Error al obtener pedidos de ecommerce: {e}")
    finally:
        if cursor:
            try:
                cursor.close()
            except: pass
        if conn:
            conn.close()

      # <-- para confirmar que sí llegan

    return render_template("ecommerce/ecommerce_pedidos.html", pedidos=pedidos)

@ecommerce.route('/ecommerce/pedidos/<path:referencia>', methods=['GET'])
@login_required
def ecommerce_pedidos(referencia):
    
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    pedido, contenido, evidencias = None, [], []
    try:
        cursor.callproc('sp_obtener_detalle_pedido_ecommerce', [referencia])
        results = list(cursor.stored_results())
        pedido = results[0].fetchone()
        contenido = results[1].fetchall()
        evidencias = results[2].fetchall()
    except Exception as e:
        print(f"Error al obtener detalle de pedido: {e}", flush=True)
    finally:
        if cursor:
            try: cursor.close()
            except: pass
        if conn:
            conn.close()

    return render_template(
        "ecommerce/ecommerce_pedidos_detalle.html",
        pedido=pedido, contenido=contenido, evidencias=evidencias
    )
@ecommerce.route('/ecommerce/evidencia/<path:ruta_archivo>')
@login_required
def ver_evidencia(ruta_archivo):
    ruta_normalizada = ruta_archivo.replace('\\', '/')
    ruta_absoluta = os.path.normpath(os.path.join(current_app.root_path, ruta_normalizada))
    base_dir = os.path.normpath(current_app.root_path)

    # Seguridad: que no se pueda escapar de la raíz del proyecto con ../
    if not ruta_absoluta.startswith(base_dir):
        os.abort(403)

    directorio, nombre_archivo = os.path.split(ruta_absoluta)
    return send_from_directory(directorio, nombre_archivo)