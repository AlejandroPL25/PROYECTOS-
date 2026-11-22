from flask import Blueprint, current_app, flash, render_template, request, redirect, url_for, send_from_directory, jsonify
from flask_login import login_required, current_user
from werkzeug.utils import secure_filename
from db.db import conectar_db, sp_uno, sp_todos
from datetime import datetime
import os

from routes.operadores.Operador import safe_fetch_one, safe_fetch_all, allowed_file, procesar_y_guardar_imagen

UPLOAD_FOLDER = 'uploads/evidencias'
chofer = Blueprint('chofer', __name__, url_prefix='/chofer')
ALLOWED_EXTENSIONS = {'png', 'jpg', 'jpeg'}

# ==============================================================================
# 1. RUTA: BUSCAR ORDEN
# ==============================================================================
@chofer.route('/buscar')
@login_required
def chofer_buscar():
    return render_template('choferes/chofer_buscar.html')


# ==============================================================================
# 2. RUTA: DETALLE DE LA ORDEN DE SURTIDO (SOPORTA MÚLTIPLES CAMIONES)
# ==============================================================================
@chofer.route('/detalle')
@login_required
def chofer_detalle():
    os_numero = request.args.get('orden_surtido')
    if not os_numero:
        flash("Por favor ingrese un número de orden válido.", "warning")
        return redirect(url_for('chofer.chofer_buscar'))

    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)

    try:
        cursor.callproc('sp_validar_asignacion_chofer', [os_numero, current_user.real_id])
        asignacion = safe_fetch_one(cursor)

        if not asignacion:
            flash("🚫 Acceso Denegado: Esta orden de surtido no te corresponde o no está asignada.", "danger")
            return redirect(url_for('chofer.chofer_buscar'))

        # SECCIÓN MODIFICADA: filtramos por el chofer logueado, para que
        # cada cuenta vea únicamente SU propio camión/unidad asignada,
        # aunque la orden tenga varios choferes/camiones asignados.
        cursor.callproc('sp_obtener_datos_envio', [os_numero, current_user.real_id])
        envio = safe_fetch_one(cursor)

        chofer_asignado = "No asignado"
        unidad_asignada = "No especificada"
        auxiliares_asignados = []

        if envio:
            unidad_asignada = envio.get('unidad_transporte') or "No especificada"
            chofer_asignado = f"{envio.get('chofer_nombre', 'No asignado')} {envio.get('chofer_apellido', '')}".strip()

            if envio.get('aux1_nombre'): auxiliares_asignados.append(f"{envio['aux1_nombre']} {envio['aux1_apellido']}")
            if envio.get('aux2_nombre'): auxiliares_asignados.append(f"{envio['aux2_nombre']} {envio['aux2_apellido']}")
            if envio.get('aux3_nombre'): auxiliares_asignados.append(f"{envio['aux3_nombre']} {envio['aux3_apellido']}")

        cursor.callproc('sp_buscar_pedido_orden_surtido', [os_numero])
        order = safe_fetch_one(cursor)

        if not order:
            flash("Orden no encontrada en el sistema.", "danger")
            return redirect(url_for('chofer.chofer_buscar'))

        cursor.callproc('sp_mostrar_contenido_pedido', [os_numero])
        items = safe_fetch_all(cursor)

        bultos_info = {}
        for i in items:
            cid = i['id_pedido_caja']
            if cid not in bultos_info:
                res_caja = sp_uno(cursor, 'sp_obtener_caja_surtido_por_id', [cid])
 
                tipo_nombre = "Pallet" if res_caja and res_caja['es_pallet'] == 1 else "Caja"
                num_visual = res_caja['numero_caja'] if res_caja and res_caja.get('numero_caja') is not None else cid
 
                bultos_info[cid] = {
                    'tipo': tipo_nombre,
                    'numero': num_visual,
                    'productos': []
                }
            bultos_info[cid]['productos'].append(i)

        total_unidades = len(bultos_info)
 
        pdf_path = os.path.join('PDFs', 'ordenes', str(order['id']), f"CLI-{order['orden_surtido']}.pdf")
        tiene_pdf = os.path.exists(pdf_path)

        # SECCIÓN NUEVA: traer las fotos que este chofer ya subió antes para
        # esta orden (por ejemplo si recargó la página o volvió más tarde),
        # para que el preview no se sienta "vacío" aunque ya estén a salvo
        # en el servidor. Se filtra por id_operador para que cada chofer
        # solo vea/borre sus propias fotos, aunque la orden tenga varios
        # choferes asignados.
        evidencias_previas = sp_todos(
            cursor, 'sp_listar_evidencias_pedido',
            [order['id'], 'FOTO_FACTURA,FOTO_ENTREGA,FOTO_INCIDENCIA', current_user.real_id]
        )

        fotos_factura_previas = [e for e in evidencias_previas if e['tipo'] == 'FOTO_FACTURA']
        fotos_entrega_previas = [e for e in evidencias_previas if e['tipo'] == 'FOTO_ENTREGA']
        fotos_incidencia_previas = [e for e in evidencias_previas if e['tipo'] == 'FOTO_INCIDENCIA']

    except Exception as e:
        flash(f"Error al cargar el detalle: {str(e)}", "danger")
        print(f"Error chofer_detalle: {e}")
        return redirect(url_for('chofer.chofer_buscar'))
    finally:
        if cursor: cursor.close()
        if conn: conn.close()

    return render_template(
        'choferes/chofer_detalle.html',
        order=order,
        bultos=bultos_info,
        total_unidades=total_unidades,
        tiene_pdf=tiene_pdf,
        chofer_asignado=chofer_asignado,
        unidad_asignada=unidad_asignada,
        auxiliares_asignados=auxiliares_asignados,
        fotos_factura_previas=fotos_factura_previas,
        fotos_entrega_previas=fotos_entrega_previas,
        fotos_incidencia_previas=fotos_incidencia_previas
    )


# ==============================================================================
# 3. RUTA NUEVA: SUBIR FOTOS INMEDIATAMENTE (AJAX)
# ==============================================================================
@chofer.route('/subir_foto_inmediata', methods=['POST'])
@login_required
def subir_foto_inmediata():
    oid = request.form.get('order_id')
    tipo_evidencia = request.form.get('tipo_evidencia') # 'FOTO_FACTURA', 'FOTO_ENTREGA', o 'FOTO_INCIDENCIA'
    archivo = request.files.get('foto')

    if not oid or not archivo or not allowed_file(archivo.filename):
        return jsonify({"success": False, "mensaje": "Archivo inválido o datos faltantes."}), 400

    conn = conectar_db()
    cursor = conn.cursor()

    try:
        # Determinar subcarpeta según el tipo
        if tipo_evidencia == 'FOTO_FACTURA':
            subcarpeta, prefijo = 'facturas', 'factura'
        elif tipo_evidencia == 'FOTO_ENTREGA':
            subcarpeta, prefijo = 'entregas_chofer', 'foto_entrega'
        else:
            subcarpeta, prefijo = 'incidencias', 'incidencia'

        folder = os.path.join(UPLOAD_FOLDER, f'order_{oid}', subcarpeta)
        os.makedirs(folder, exist_ok=True)

        ext = archivo.filename.rsplit('.', 1)[1].lower()
        filename = f"{prefijo}_{datetime.now().strftime('%Y%m%d_%H%M%S')}.{ext}"
        ruta = os.path.join(folder, secure_filename(filename))

        # Guardar en disco y base de datos
        procesar_y_guardar_imagen(archivo, ruta)
        cursor.callproc('sp_insertar_evidencia', (oid, ruta, tipo_evidencia, current_user.real_id))
        conn.commit()

        return jsonify({"success": True, "mensaje": "Foto guardada de forma segura."})
    except Exception as e:
        if conn: conn.rollback()
        return jsonify({"success": False, "mensaje": str(e)}), 500
    finally:
        if cursor: cursor.close()
        if conn: conn.close()


# ==============================================================================
# 4. RUTA: FINALIZAR ENTREGA (SOPORTA MÚLTIPLES FOTOS POR CAMPO)
# ==============================================================================
@chofer.route('/finalizar', methods=['POST'])
@login_required
def chofer_finalizar():
    oid = request.form.get('order_id')
    os_num = request.form.get('orden_surtido')
    recibido = request.form.get('recibido_por')
    incidencias_texto = request.form.get('incidencias')

    # Listas de archivos (uno o varios por campo)
    fotos_entrega = request.files.getlist('fotos_entrega[]')
    fotos_factura = request.files.getlist('fotos_factura[]')
    fotos_incidencia = request.files.getlist('fotos_incidencia[]')

    conn = conectar_db()
    cursor = conn.cursor()

    def guardar_lote(archivos, subcarpeta, prefijo, tipo_evidencia):
        """Guarda cada archivo de la lista y registra su evidencia."""
        if not archivos:
            return 0
        guardados = 0
        folder = os.path.join(UPLOAD_FOLDER, f'order_{oid}', subcarpeta)
        os.makedirs(folder, exist_ok=True)

        for idx, archivo in enumerate(archivos, start=1):
            if archivo and archivo.filename and allowed_file(archivo.filename):
                ext = archivo.filename.rsplit('.', 1)[1].lower()
                filename = f"{prefijo}_{datetime.now().strftime('%Y%m%d_%H%M%S')}_{idx}.{ext}"
                ruta = os.path.join(folder, secure_filename(filename))

                procesar_y_guardar_imagen(archivo, ruta)
                cursor.callproc('sp_insertar_evidencia', (oid, ruta, tipo_evidencia, current_user.real_id))
                guardados += 1
        return guardados

    try:
        # Nota: Si usas la carga por AJAX, estas 3 llamadas de 'guardar_lote' 
        # simplemente se saltarán si los inputs llegan vacíos. Si el chofer
        # sube la foto en el momento final sin AJAX, se guardarán aquí.
        guardar_lote(fotos_factura, 'facturas', 'factura', 'FOTO_FACTURA')
        guardar_lote(fotos_entrega, 'entregas_chofer', 'foto_entrega', 'FOTO_ENTREGA')
        
        hay_texto_incidencia = bool(incidencias_texto and incidencias_texto.strip())
        hay_fotos_incidencia = any(f and f.filename for f in fotos_incidencia)

        if hay_texto_incidencia or hay_fotos_incidencia:
            guardar_lote(fotos_incidencia, 'incidencias', 'incidencia', 'FOTO_INCIDENCIA')

            descripcion_final = incidencias_texto.strip() if incidencias_texto else ""
            sp_todos(cursor, 'sp_guardar_incidencia_envio', [oid, descripcion_final])

        # ----------------------------------------------------------------------
        # Actualizar datos generales de control en 'orders' (Coma arreglada aquí)
        # ----------------------------------------------------------------------
        sp_todos(cursor, 'sp_registrar_recepcion_pedido', [oid, recibido])
        cursor.callproc('sp_modificar_status_pedido', [oid, 6])

        conn.commit()
        flash("📦 Entrega e incidencias registradas con éxito.", "success")

    except Exception as e:
        conn.rollback()
        flash(f"Error crítico al procesar la entrega: {str(e)}", "danger")
        print(f"Error chofer_finalizar: {e}")

    finally:
        if cursor:
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: conn.close()

    return redirect(url_for('chofer.chofer_buscar'))


# ==============================================================================
# 6. RUTA: VISUALIZACIÓN DEL PDF EN EL NAVEGADOR
# ==============================================================================
@chofer.route('/ver_pdf_entrega/<int:order_id>/<string:orden_surtido>')
@login_required
def ver_pdf_entrega(order_id, orden_surtido):
    directorio = os.path.join(current_app.root_path, 'PDFs', 'ordenes', str(order_id))
    nombre_archivo = f"CLI-{orden_surtido}.pdf"
    return send_from_directory(directorio, nombre_archivo)


# ==============================================================================
# 7. RUTA: VER UNA FOTO DE EVIDENCIA YA GUARDADA (para el preview tras F5)
# ==============================================================================
@chofer.route('/ver_evidencia/<int:evidencia_id>')
@login_required
def ver_evidencia(evidencia_id):
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    try:
        # Solo se puede ver una evidencia si es del propio chofer logueado
        fila = sp_uno(cursor, 'sp_obtener_evidencia_por_id', [evidencia_id, current_user.real_id])
        if not fila:
            return "Evidencia no encontrada.", 404

        ruta_completa = os.path.join(current_app.root_path, fila['ruta_archivo'])
        directorio = os.path.dirname(ruta_completa)
        nombre_archivo = os.path.basename(ruta_completa)
        return send_from_directory(directorio, nombre_archivo)
    finally:
        if cursor: cursor.close()
        if conn: conn.close()


# ==============================================================================
# 8. RUTA: BORRAR UNA FOTO DE EVIDENCIA YA GUARDADA (AJAX)
# ==============================================================================
@chofer.route('/borrar_foto/<int:evidencia_id>', methods=['POST'])
@login_required
def borrar_foto(evidencia_id):
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    try:
        # Solo se puede borrar una evidencia propia (misma protección que ver_evidencia)
        fila = sp_uno(cursor, 'sp_obtener_evidencia_por_id', [evidencia_id, current_user.real_id])
        if not fila:
            return jsonify({"success": False, "mensaje": "No encontrada o no te pertenece."}), 404

        sp_todos(cursor, 'sp_eliminar_evidencia', [evidencia_id, current_user.real_id])
        conn.commit()

        # Borrado del archivo en disco: si falla (ej. ya no existe), no importa,
        # lo esencial es que ya se quitó el registro de la base de datos.
        ruta_absoluta = os.path.join(current_app.root_path, fila['ruta_archivo'])
        if os.path.exists(ruta_absoluta):
            try:
                os.remove(ruta_absoluta)
            except Exception:
                pass

        return jsonify({"success": True, "mensaje": "Foto eliminada."})
    except Exception as e:
        if conn: conn.rollback()
        return jsonify({"success": False, "mensaje": str(e)}), 500
    finally:
        if cursor: cursor.close()
        if conn: conn.close()