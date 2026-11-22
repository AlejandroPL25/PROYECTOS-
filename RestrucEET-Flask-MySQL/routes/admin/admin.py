import base64
from io import BytesIO
import os
from db.db import semaforo_pdf, conectar_db, sp_uno, sp_todos, obtener_sucursal_admin
from routes.operadores.utils import url_publica, config_pdfkit
from flask import Blueprint, current_app, make_response, render_template, request, jsonify, redirect, send_from_directory, url_for, flash
from flask_login import login_required, current_user
import mysql
import pdfkit
import qrcode

admin_bp = Blueprint('admin_bp', __name__, url_prefix='/admin')

# Ruta para el menú principal del admin
@admin_bp.route('/', methods=['GET'])
@login_required
def admin_menu():
    if current_user.role != 'admin':
        return "Acceso denegado", 403
    return render_template('admin/admin_menu.html')

# Ruta para que el admin vea todos los pedidos
@admin_bp.route('/pedidos', methods=['GET'])
@login_required
def admin_ver_pedidos():
    # 1. Atrapamos en qué página estamos y si hay texto de búsqueda
    page = request.args.get('page', 1, type=int)
    q = request.args.get('q', '') 
    per_page = 15 
    
    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        offset = (page - 1) * per_page

        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        if q:
            # A) LÓGICA CUANDO EL USUARIO BUSCA ALGO (Usando SPs)
            search_term = f"%{q}%"
            
            # 1. SP para contar los resultados (Paginación)
            cursor.callproc('sp_admin_buscar_pedidos_count', [search_term, sucursal_del_admin])
            for result in cursor.stored_results():
                total_records = result.fetchone()['total']
                result.fetchall() # Importante: limpia el buffer antes del siguiente SP
            
            # 2. SP para obtener la lista de resultados
            cursor.callproc('sp_admin_buscar_pedidos_resumen', [search_term, per_page, offset, sucursal_del_admin])
            pedidos = []
            for result in cursor.stored_results():
                pedidos = result.fetchall()

        else:
            # B) LÓGICA NORMAL (SIN BÚSQUEDA)
            # --- REEMPLAZAMOS LA CONSULTA DIRECTA PARA FILTRAR POR SUCURSAL ---
            # El SP aplica la regla TODAS / CDMX / resto de sucursales
            total_records = sp_uno(cursor, 'sp_contar_pedidos_sucursal', [sucursal_del_admin])['total']
                    
            # Llamamos a tu SP agregando la variable de sucursal
            cursor.callproc('sp_admin_ver_pedidos_resumen', [per_page, offset, sucursal_del_admin])
            pedidos = []
            for result in cursor.stored_results():
                pedidos = result.fetchall()
            

        # 2. Calculamos las páginas usando el total resultante (ya sea filtrado o total)
        total_pages = (total_records + per_page - 1) // per_page

        return render_template(
            'admin/admin_pedidos.html', 
            pedidos=pedidos, 
            page=page, 
            total_pages=total_pages
        )
    
    except mysql.connector.Error as err:
        return f"Error: {err}"
    
    finally:
        # Aspiradora de Stored Results para evitar el "Commands out of sync"
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except: pass
            
        if cursor: 
            try: cursor.close()
            except: pass
            
        if conn: 
            try: conn.close()
            except: pass
    
# Ruta para que el admin vea en detalle un pedido en específico
@admin_bp.route('/pedidos/<int:id>')
@login_required
def admin_pedido_detalle(id):
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # Pedido
        cursor.callproc('sp_admin_ver_pedido_detalle', [id])
        pedido = next(cursor.stored_results()).fetchone()

        # Contenido actual
        cursor.callproc('sp_admin_ver_contenido_pedido', [id])
        contenido = next(cursor.stored_results()).fetchall()

        # Incidencias pedido
        cursor.callproc('sp_obtener_todas_incidencias_pedido')
        todas  = next(cursor.stored_results()).fetchall()
        inc_pedido = [i for i in todas if i['order_id'] == id]

        # Incidencias producto
        cursor.callproc('sp_obtener_todas_incidencias_producto')
        todos  = next(cursor.stored_results()).fetchall()
        inc_producto = [i for i in todos if i['order_id'] == id]

        # Obtener el historial de auditoría
        # 1. Buscamos si existe una auditoría para este pedido
        auditoria_info = sp_uno(cursor, 'sp_obtener_ultima_auditoria_pedido', [id])
        
        historial_cambios = []
        if auditoria_info:
            # 2. Si existe, usamos el SP que creamos para comparar
            cursor.callproc('sp_comparar_pedido_auditoria', [auditoria_info['id']])
            resultados = next(cursor.stored_results()).fetchall()
            
            # Filtramos solo los que realmente tuvieron diferencias
            for row in resultados:
                if row['diferencia'] > 0:
                    historial_cambios.append(row)

        return render_template(
            'admin/admin_pedido_detalle.html',
            pedido=pedido,
            contenido=contenido,
            inc_pedido=inc_pedido,
            inc_producto=inc_producto,
            auditoria_info=auditoria_info, # Se envía la info de la auditoría
            historial_cambios=historial_cambios # Se envían las diferencias calculadas
        )

    except mysql.connector.Error as err:
        return f"Error: {err}"

    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass


@admin_bp.route('/incidencias')
@login_required
def listado_incidencias():
    page = request.args.get('page', 1, type=int)
    q = request.args.get('q', '').strip()
    per_page = 10
    offset = (page - 1) * per_page

    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        if q:
            # Lógica con búsqueda
            search_term = f"%{q}%"
            
            cursor.callproc('sp_contar_incidencias_busqueda', [search_term, sucursal_del_admin])
            total_records = next(cursor.stored_results()).fetchone()['total']

            cursor.callproc('sp_buscar_incidencias_paginado', [search_term, per_page, offset, sucursal_del_admin])
            pedidos = next(cursor.stored_results()).fetchall()
        else:
            # Lógica normal sin búsqueda
            cursor.callproc('sp_contar_incidencias', [sucursal_del_admin])
            total_records = next(cursor.stored_results()).fetchone()['total']

            cursor.callproc('sp_obtener_incidencias_paginado', [per_page, offset, sucursal_del_admin])
            pedidos = next(cursor.stored_results()).fetchall()

        total_pages = (total_records + per_page - 1) // per_page

        return render_template(
            'admin/Reportes_incidencias.html',
            pedidos=pedidos,
            page=page,
            total_pages=total_pages,
            search_query=q 
        )
    except Exception as e:
        print(f"Error en listado_incidencias: {e}")
        return f"Error en el servidor: {e}", 500
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except: pass
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

# Ruta para mostrar el detalle de incidencias de un pedido específico
@admin_bp.route('/incidencias/detalle/<int:orden_surtido>')
def incidencias_por_orden(orden_surtido):
    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        cursor.callproc('sp_incidencias_por_orden_surtido', (orden_surtido,))

        incidencias = []
        for result in cursor.stored_results():
            incidencias = result.fetchall()

        return render_template(
            'admin/detalle_incidencias.html',
            incidencias=incidencias,
            orden_surtido=orden_surtido
        )
    except Exception as e:
        print(f"Error en incidencias_por_orden: {e}")
        return f"Error en el servidor: {e}", 500
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except: pass
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

@admin_bp.route('/borrarPedido/<int:order_id>', methods=['GET'])
def borrar_pedido(order_id):
    conn = conectar_db()
    cursor = conn.cursor()

    try:
        # Llamamos al nuevo SP unificado que respalda y luego borra
        cursor.callproc('sp_archivar_y_borrar_registros', (order_id,))
        conn.commit()
        
        flash(f'¡El pedido #{order_id} se ha archivado y eliminado correctamente!', 'success')
    
    except Exception as e:
        # Si algo falla, hacemos rollback para proteger la base de datos
        conn.rollback() 
        print(f"Error al borrar pedido: {e}")
        flash('Hubo un error al intentar eliminar el pedido.', 'danger')
        
    finally:
        cursor.close()
        conn.close()

    # 2. Redirigir a la vista principal
    return redirect(url_for('admin_bp.admin_ver_pedidos'))    

# Ruta para que el admin vea las entregas realizadas por los choferes
@admin_bp.route('/ver_entregas_choferes')
@login_required
def ver_entregas_choferes():
    if current_user.role != 'admin':
        flash("Acceso denegado.", "danger")
        return redirect(url_for('login'))
        
    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)
        
        # El filtro por sucursal ya vive dentro del SP (antes se concatenaba al SQL)
        entregas = sp_todos(cursor, 'sp_listar_entregas_sucursal', [sucursal_del_admin])
        
        return render_template('admin/admin_ver_entregas.html', entregas=entregas)
    except Exception as e:
        print(f"Error en ver_entregas_choferes: {e}")
        return f"Error en el servidor: {e}", 500
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except: pass
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

# Ruta para que el admin vea el detalle de una entrega específica, incluyendo la firma y la foto
@admin_bp.route('/detalle_entrega_evidencia/<int:order_id>')
@login_required
def detalle_entrega_evidencia(order_id):
    if current_user.role != 'admin':
        return redirect(url_for('login'))

    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    
    # 1. Traer datos del pedido
    pedido = sp_uno(cursor, 'sp_obtener_pedido_por_id', [order_id])

    # 2. Traer evidencias fotográficas y firmas (sin filtro de tipo ni de operador)
    evidencias = sp_todos(cursor, 'sp_listar_evidencias_pedido', [order_id, None, None])
    
    # Separar la firma y la foto usando Python
    firma = next((e for e in evidencias if e['tipo'] == 'FIRMA'), None)
    foto = next((e for e in evidencias if e['tipo'] == 'FOTO_ENTREGA'), None)
    
    cursor.close()
    conn.close()
    return render_template('admin/admin_detalle_entrega.html', pedido=pedido, firma=firma, foto=foto)

@admin_bp.route('/api/admin_agregar_serie', methods=['POST'])
@login_required
def admin_agregar_serie():
    order_id = request.form.get('order_id')
    status_pos = request.form.get('status_pos')
    id_pedido_caja = request.form.get('id_pedido_caja')
    series_code = request.form.get('series_code')
    upc = request.form.get('upc', '') 
    
    conn = conectar_db()
    cursor = conn.cursor()
    try:
        # Reutilizamos tu SP existente de surtido
        cursor.callproc('sp_registrar_serie', [order_id, id_pedido_caja, series_code, upc, 1])
        conn.commit()
        flash(f"Serie {series_code} agregada correctamente al pedido.", "success")
    except Exception as e:
        if conn: conn.rollback()
        flash(f"Error al agregar serie: {str(e)}", "danger")
    finally:
        if cursor:
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: conn.close()
        
    return redirect(url_for('admin_soli_rs.modificar_status', id_pedido=order_id, status_pos=status_pos))

@admin_bp.route('/api/admin_eliminar_serie', methods=['POST'])
@login_required
def admin_eliminar_serie():
    order_id = request.form.get('order_id')
    status_pos = request.form.get('status_pos')
    series_code = request.form.get('series_code')
    # Capturamos la bandera desde el formulario. Por defecto será 0 si no viene.
    restar_inventario = int(request.form.get('restar_inventario', 0)) 
    
    conn = conectar_db()
    cursor = conn.cursor()
    try:
        # Pasamos el tercer parámetro al SP
        cursor.callproc('sp_eliminar_serie_escaneada', [series_code, order_id, restar_inventario])
        conn.commit()
        
        # Mandamos un mensaje diferente dependiendo de lo que se hizo
        if restar_inventario == 1:
            flash(f"Serie {series_code} eliminada y descontada del pedido en curso.", "success")
        else:
            flash(f"Serie {series_code} eliminada correctamente (Sin afectar inventario).", "success")
            
    except Exception as e:
        if conn: conn.rollback()
        flash(f"Error al eliminar serie: {str(e)}", "danger")
    finally:
        if cursor:
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: conn.close()
        
    return redirect(url_for('admin_soli_rs.modificar_status', id_pedido=order_id, status_pos=status_pos))

# Ruta para mostrar evidencias (fotos)
@admin_bp.route('/api/ver_evidencia/<int:order_id>/<string:tipo>')
@login_required
def ver_evidencia(order_id, tipo):
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    
    # Buscamos la ruta exacta en la base de datos usando el ID del pedido y el tipo (FIRMA o FOTO_ENTREGA)
    evidencia = sp_uno(cursor, 'sp_listar_evidencias_pedido', [order_id, tipo, None])
    
    cursor.close()
    conn.close()

    if evidencia and evidencia['ruta_archivo']:
        # app.root_path asegura que busque desde la carpeta principal de tu "Proyecto"
        ruta_absoluta = os.path.join(current_app.root_path, evidencia['ruta_archivo'])
        
        if os.path.exists(ruta_absoluta):
            # os.path separa automáticamente la carpeta del nombre del archivo, sin importar si es Windows o Mac
            directorio = os.path.dirname(ruta_absoluta)
            archivo = os.path.basename(ruta_absoluta)
            return send_from_directory(directorio, archivo)
            
    return "Imagen no encontrada", 404

# Ruta para generar PDF
@admin_bp.route('/api/generarPDF/<orden_surtido>', methods=['GET', 'POST'])
@login_required
def generarPDF(orden_surtido):
    order_id = request.args.get('order_id')
    
    # 1. Declarar variables vacías al inicio
    conn = None
    cursor = None
    pedido = None
    contenido = []
    admin_data = None
    fotos = []
    firma_base64 = None
    
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        config = config_pdfkit()

        # A. Obtener datos básicos del pedido
        cursor.callproc('sp_buscar_pedido_orden_surtido_pdf', [orden_surtido])
        pedido = next(cursor.stored_results()).fetchone()
        
        if not pedido:
            return "Pedido no encontrado", 404

        # B. Obtener el desglose de productos para la tabla
        cursor.callproc('sp_llamar_registros_pdf', [order_id])
        contenido = next(cursor.stored_results()).fetchall()

        # C. Obtener nombre del administrador que supervisó
        cursor.callproc('sp_traer_nombre_admin_por_order', [order_id])
        admin_data = next(cursor.stored_results()).fetchone()

        # D. Obtener evidencias fotográficas (Antes y Después del pesaje)
        cursor.callproc('sp_traer_evidencias_pdf', [order_id])
        evidencias = next(cursor.stored_results()).fetchall()
        
        cursor.callproc('sp_traer_evidencias_pdf_despues', [order_id])
        evidenciasD = next(cursor.stored_results()).fetchall()

        # Procesar fotos de bultos a Base64
        todas_evidencias = evidencias + evidenciasD
        for e in todas_evidencias:
            ruta = e['ruta_archivo']
            if ruta and os.path.exists(ruta):
                with open(ruta, "rb") as img_file:
                    img_base64 = base64.b64encode(img_file.read()).decode('utf-8')
                    fotos.append({'base64': img_base64})

        # E. BUSCAR LA FIRMA DEL CLIENTE (¡Debe ser antes de cerrar la conexión!)
        res_firma = sp_uno(cursor, 'sp_listar_evidencias_pedido', [order_id, 'FIRMA', None])
        
        if res_firma and os.path.exists(res_firma['ruta_archivo']):
            with open(res_firma['ruta_archivo'], "rb") as f:
                firma_base64 = base64.b64encode(f.read()).decode('utf-8')

        # 🚨 ¡EXTRAER Y SOLTAR! Cerramos la conexión una vez que tenemos TODO de la DB 🚨
        try:
            for _r in cursor.stored_results():
                _r.fetchall()
        except: pass
        cursor.close()
        conn.close()
        cursor = None
        conn = None

        # F. Generar QR de trazabilidad
        qr_url = url_publica(f"/api/qr_registros/{orden_surtido}?order_id={order_id}")
        qr = qrcode.QRCode(
            version=1,
            error_correction=qrcode.constants.ERROR_CORRECT_H,
            box_size=10,
            border=4
        )
        qr.add_data(qr_url)
        qr.make(fit=True)
        img = qr.make_image(fill_color="black", back_color="white")

        # Convertir QR a base64
        buffer = BytesIO()
        img.save(buffer, format="PNG")
        qr_base64 = base64.b64encode(buffer.getvalue()).decode('utf-8')

        # G. Renderizar HTML con todos los datos (incluyendo firma y fotos)
        html = render_template(
            'pdf/generadorPDF.html',
            orden_surtido=orden_surtido,
            order_id=order_id,
            pedido=pedido,
            contenido=contenido,
            admin_data=admin_data,
            qr_base64=qr_base64,
            fotos=fotos,
            firma_img=firma_base64,
            recibido_por=pedido.get('recibido_por')
        )

        # H. Generar PDF con configuración de seguridad
        options = {
            'encoding': 'UTF-8',
            'enable-local-file-access': None,
            'quiet': ''
        }
        
        with semaforo_pdf:
            pdf = pdfkit.from_string(
                html,
                False,
                options=options,
                configuration=config
            )

        # I. Responder con el PDF al navegador
        response = make_response(pdf)
        response.headers['Content-Type'] = 'application/pdf'
        response.headers['Content-Disposition'] = f'inline; filename=CLI-{orden_surtido}.pdf'

        return response

    except Exception as e:
        current_app.logger.error(f"Error al generar PDF para {orden_surtido}: {str(e)}")
        return f"Error interno: {str(e)}", 500

    finally:
        # Limpieza final de seguridad para el Pool de conexiones
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

# Ruta para ver los comentarios de las solicitudes
@admin_bp.route('/api/comentarios', methods=['GET'])
@login_required
def comentarios():
    order_id = request.args.get('order_id')

    # 1. Declarar vacías al inicio
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        cursor.callproc('sp_listar_comentarios', [order_id])
        comentarios = []
        for result in cursor.stored_results():
            comentarios = result.fetchall()

        cursor.callproc('sp_comentarios_incidencia', [order_id])
        comentarios1 = []
        for result in cursor.stored_results():
            comentarios1 = result.fetchall()
            
        # 2. BORRAMOS LOS CLOSE() QUE ESTABAN AQUÍ

        return render_template(
            'admin/comentarios.html',
            order_id=order_id,
            comentarios=comentarios,
            comentarios1=comentarios1
        )

    except Exception as e:
        return jsonify({"error": str(e)}), 500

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

@admin_bp.route('/evidencias_empaque')
@login_required
def ver_evidencias_empaque():
    if current_user.role != 'admin':
        return redirect(url_for('login'))

    # 1. Atrapamos en qué página estamos y qué estamos buscando
    page = request.args.get('page', 1, type=int)
    search_query = request.args.get('q', '', type=str).strip()
    per_page = 12  # Mostrará 12 tarjetas por página

    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)
        
        # El filtro de sucursal y el del buscador (vacío = sin filtro) viven en los SPs
        busqueda = search_query or None

        # Contar el total de registros para armar la paginación
        total_records = sp_uno(cursor, 'sp_admin_evidencias_contar', [sucursal_del_admin, busqueda])['total']

        # Matemáticas para saber cuántas páginas se necesitan
        total_pages = (total_records + per_page - 1) // per_page
        offset = (page - 1) * per_page

        # Traer solo los 12 pedidos de la página actual
        pedidos_con_fotos = sp_todos(cursor, 'sp_admin_evidencias_listar',
                                     [sucursal_del_admin, busqueda, per_page, offset])
        
        return render_template('admin/admin_evidencias.html', 
                               pedidos_con_fotos=pedidos_con_fotos,
                               page=page,
                               total_pages=total_pages,
                               search_query=search_query)
                               
    except Exception as e:
        print(f"Error cargando evidencias: {e}")
        flash("Ocurrió un error al cargar las evidencias.", "danger")
        return redirect(url_for('admin_bp.admin_menu'))
        
    finally:
        if cursor: 
            try: cursor.close() 
            except: pass
        if conn: 
            try: conn.close() 
            except: pass

@admin_bp.route('/api/ver_foto/<int:foto_id>')
@login_required
#   # Opcional
def ver_foto(foto_id):
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    
    # Buscamos la ruta usando el ID único de la tabla evidencias_pedido
    evidencia = sp_uno(cursor, 'sp_obtener_evidencia_por_id', [foto_id, None])
    
    cursor.close()
    conn.close()

    if evidencia and evidencia['ruta_archivo']:
        ruta_absoluta = os.path.join(current_app.root_path, evidencia['ruta_archivo'])
        if os.path.exists(ruta_absoluta):
            directorio = os.path.dirname(ruta_absoluta)
            archivo = os.path.basename(ruta_absoluta)
            # send_from_directory autoriza a Flask a mostrar el archivo seguro
            return send_from_directory(directorio, archivo)
            
    return "Imagen no encontrada", 404


@admin_bp.route('/api/obtener_rutas_fotos/<int:order_id>', methods=['GET'])
@login_required
def obtener_rutas_fotos(order_id):
    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        
        # ¡Cambio aquí! Traemos el 'id' en lugar de la 'ruta_archivo'
        evidencias = sp_todos(cursor, 'sp_listar_evidencias_pedido',
                              [order_id, 'ANTES_PESO,DESPUES_PESO', None])
        # Mismo orden que antes: primero por tipo y luego por id
        evidencias = sorted(evidencias, key=lambda e: (e['tipo'], e['id']))
        
        fotos = []
        for e in evidencias:
            fotos.append({
                'id': e['id'],     # Mandamos el ID al JavaScript
                'tipo': e['tipo']
            })
            
        return jsonify({'fotos': fotos})
        
    except Exception as e:
        return jsonify({'error': str(e)}), 500
        
    finally:
        if cursor: 
            try: cursor.close() 
            except: pass
        if conn: 
            try: conn.close() 
            except: pass


@admin_bp.route('/api/admin_mover_series_bulk', methods=['POST'])
@login_required
def admin_mover_series_bulk():
    data = request.get_json()
    order_id = data.get('order_id')
    moves = data.get('moves', []) # Recibe: [{'serie': '123', 'dest_id': '4'}, ...]

    if not order_id or not moves:
        return jsonify({"success": False, "error": "Datos incompletos"})

    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        for move in moves:
            serie = move['serie']
            caja_destino_id = move['dest_id']
            
            # 1. Obtener la ubicación original del producto
            reg = sp_uno(cursor, 'sp_obtener_registro_por_serie', [serie, order_id])
            if not reg: continue
            
            caja_origen_id = reg['id_pedido_caja']
            upc = reg['upc']

            # Si el destino es igual al origen, ignoramos el movimiento
            if str(caja_origen_id) == str(caja_destino_id): 
                continue

            # 2-4. El SP mueve la serie, resta 1 pieza en la caja origen y suma 1 en la
            # destino (si la destino no tenía ese producto, clona el renglón de origen)
            sp_todos(cursor, 'sp_mover_serie_caja', [order_id, serie, upc, caja_origen_id, caja_destino_id])

        # 5. Limpieza final: Eliminar filas de la caja origen que se hayan quedado en cero
        sp_todos(cursor, 'sp_eliminar_content_vacio', [order_id])
        
        conn.commit()
        return jsonify({"success": True})

    except Exception as e:
        if conn: conn.rollback()
        return jsonify({"success": False, "error": str(e)})
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass