from flask import Blueprint, render_template, request, jsonify, redirect, url_for
from flask_login import login_required, current_user
from db.db import conectar_db, obtener_sucursal_admin

admin_soli_rs = Blueprint('admin_soli_rs', __name__, url_prefix='/admin')

# Ruta para que el admin vea todas las solicitudes de resurtido
@admin_soli_rs.route('/solicitudes_resurtido', methods=['GET', 'POST'])
@login_required
def admin_solicitudes_resurtido():
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)

    try:
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        # Obtener solicitudes de cambio de estado filtradas por sucursal
        cursor.callproc('sp_listar_solicitudes_pendientes', [sucursal_del_admin])
        solicitudes1 = []
        for result in cursor.stored_results():
            solicitudes1 = result.fetchall()
        
        # Obtener todos los administradores para mapear ID -> nombre completo
        cursor.callproc('sp_obtener_admin_mapear_id')
        admins = []
        for result in cursor.stored_results():
            admins = result.fetchall()
        admin_dict = {a['id']: f"{a['nombre']} {a['apellido']}" for a in admins}

        # Reemplazar autorizado_por por nombre completo
        for s in solicitudes1:
            if s.get('autorizado_por'):
                s['autorizado_por'] = admin_dict.get(s['autorizado_por'], s['autorizado_por'])
            else:
                s['autorizado_por'] = '-'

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
    
    return render_template( 
        "admin/admin_solicitudes_resurtido.html",
        solicitudes1=solicitudes1
    )

# Ruta para autorizar resurtir pedidos (GET para mostrar, POST para procesar)
@admin_soli_rs.route('/autorizar_resurtido/<int:order_id>', methods=['POST', 'GET'])
@login_required
def admin_autorizar_resurtido(order_id):

    if request.method == 'POST':    
        data = request.get_json()
        comentario = data.get('comentario')
        solicitud_id = data.get('solicitud_id')
        tipo_decision = data.get('tipo_decision') 
        admin_id = current_user.real_id 

        try:
            conn = conectar_db()
            cursor = conn.cursor()

            if solicitud_id:
                # SP que activa los botones insertando en autorizaciones_resurtido
                cursor.callproc('sp_aprobar_solicitud_status', [int(solicitud_id), int(admin_id), tipo_decision, comentario])
            else:
                # Tu SP original de autorización por si no hay solicitud_id
                autorizado_por = f"{current_user.nombre} {current_user.apellido}"
                autorizado_flag = int(data.get('autorizado_flag', 1))
                cursor.callproc('sp_autorizar_resurtido_admin', [order_id, autorizado_flag, autorizado_por, comentario])

            conn.commit()
            cursor.close()
            conn.close()
            return jsonify({"success": True})

        except Exception as e:
            print(f"❌ Error en POST: {e}")
            return jsonify({"error": str(e)}), 500

    # --- MÉTODO GET ---
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # LLAMADA AL NUEVO SP
        cursor.callproc('sp_obtener_solicitud_pendiente', [order_id])
        
        solicitud_id = None
        # Recuperamos el resultado del SELECT dentro del SP
        for result in cursor.stored_results():
            fila = result.fetchone()
            if fila:
                solicitud_id = fila['id']

        cursor.close()
        conn.close()

        return render_template(
            'admin/admin_autorizar_resurtido.html',
            order_id=order_id,
            solicitud_id=solicitud_id
        )

    except Exception as e:
        print(f"❌ Error en GET: {e}")
        return "Error al cargar la página", 500
    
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
    
# Ruta para aprobar solicitud de resurtido vía JS
@admin_soli_rs.route('/aprobar_solicitud', methods=['POST'])
@login_required
def aprobar_solicitud():
    try:
        data = request.get_json()
        solicitud_id = data.get('solicitud_id')
        
        # 1. Recuperamos el tipo_decision que manda el JS (o ponemos uno por defecto)
        tipo_decision = data.get('tipo_decision', 'cambio_status')
        
        # 2. Creamos un comentario por defecto para que la BD no se queje
        comentario = "Aprobado"
        
        admin_id = current_user.real_id

        conn = conectar_db()
        cursor = conn.cursor()

        # 3. ¡Ahora sí le pasamos los 4 argumentos que exige el Stored Procedure!
        cursor.callproc(
            'sp_aprobar_solicitud_status',
            [int(solicitud_id), int(admin_id), tipo_decision, comentario]
        )

        conn.commit()
        cursor.close()
        conn.close()

        return jsonify({"success": True})

    except Exception as e:
        # Importante: siempre es bueno imprimir el error en consola para depurar
        print(f"Error al aprobar solicitud: {e}") 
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
    
# Ruta para que el admin vea el formulario de rechazo de una solicitud
@admin_soli_rs.route('/rechazar_solicitud/<int:solicitud_id>/<int:order_id>', methods=['GET'])
@login_required
def mostrar_form_rechazo(solicitud_id, order_id):
    return render_template(
        'admin/rechazar_solicitud.html',
        solicitud_id=solicitud_id,
        order_id=order_id
    )


#usa blueprint de admin, hay que checar eso en el redirect linea 250
# Ruta para procesar el rechazo de una solicitud
@admin_soli_rs.route('/procesar_rechazo', methods=['POST'])
@login_required
def procesar_rechazo():
    try:
        solicitud_id = int(request.form['solicitud_id'])
        order_id = int(request.form['order_id'])
       
        comentario = request.form['comentario']
        admin_id = current_user.real_id  # o el ID del admin logueado

        conn = conectar_db()
        cursor = conn.cursor()

        # 1️⃣ Cambiar el status de la solicitud
        cursor.callproc('sp_rechazar_solicitud_status', [solicitud_id, admin_id])

        # 2️⃣ Insertar el comentario
        cursor.callproc(
            'sp_insert_comentario',
            [order_id,  admin_id, None, comentario]
        )

        cursor.callproc('sp_eliminar_registros_por_order_id', [order_id])
        
        conn.commit()
        cursor.close()
        conn.close()

        # Redirigir a la vista principal del admin
        return redirect(url_for('admin_bp.admin_menu'))

    except Exception as e:
        return f"Error al procesar el rechazo: {str(e)}", 500
    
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
    
#posiblemente no se este utilizando esta funcion
@admin_soli_rs.route('/cerrar_parcial_definitivo/<int:order_id>', methods=['POST'])
@login_required
def cerrar_parcial_definitivo(order_id):
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        operador_id = current_user.real_id 
        motivo = "Solicitud para habilitar botones de resurtido"

        # Llamada al SP corregido
        cursor.callproc('sp_solicitar_resurtido_operador', [order_id, operador_id, motivo])
        
        conn.commit()
        cursor.close()
        conn.close()

        return jsonify({'status': 'success', 'message': 'Solicitud enviada. Espera la aprobación del administrador.'}), 200

    except Exception as e:
        print(f"❌ Error: {e}")
        return jsonify({'status': 'error', 'message': str(e)}), 500
    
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
    
# Ruta para modificar el status de cualquier pedido existente 
@admin_soli_rs.route('/api/admin_modificar_status', methods=['GET', 'POST'])
@login_required
def modificar_status():
    # Capturamos el ID del pedido (Siempre debe estar presente)
    pedido_id = request.form.get('id_pedido') if request.method == "POST" else request.args.get('id_pedido')
    
    # Capturamos el status_pos (Solo estará presente cuando guardes cambios)
    status_pos = request.form.get('status_pos') if request.method == "POST" else request.args.get('status_pos')
    
    result = None
    columns = None 
    registros_agrupados = {}
    cajas = []

    # CORRECCIÓN: Entramos a buscar la información solo comprobando que exista el ID
    if pedido_id:
        order_id_int = int(pedido_id)
        conn = None
        
        try:
            conn = conectar_db()
            
            # 1. Modificar status SOLO si se envió el formulario (POST) y trae status
            if request.method == "POST" and status_pos:
                status_pos_int = int(status_pos)
                cursor1 = conn.cursor()
                cursor1.callproc('sp_modificar_status_pedido', [order_id_int, status_pos_int])
                conn.commit()
                for r in cursor1.stored_results():
                    columns = r.column_names
                    result = r.fetchall()
                cursor1.close()

            # 2. Obtener todos los registros para la pestaña Eliminar (SIEMPRE se ejecuta)
            cursor2 = conn.cursor() 
            cursor2.callproc('sp_obtener_todos_registros', [order_id_int])
            registros_crudos = []
            for r in cursor2.stored_results():
                registros_crudos = r.fetchall()
            cursor2.close()

            # 3. AGRUPAR REGISTROS 
            for reg in registros_crudos:
                # Índices basados en sp_obtener_todos_registros: 6 = numero_caja, 7 = es_pallet
                num_caja = reg[6] if len(reg) > 6 and reg[6] is not None else "N/A"
                es_pallet = reg[7] if len(reg) > 7 and reg[7] is not None else 0
                
                tipo_cont = "Pallet" if es_pallet == 1 else "Caja"
                caja_nombre = f"{tipo_cont} #{num_caja}" if num_caja != "N/A" else "Contenedor Desconocido"
                
                if caja_nombre not in registros_agrupados:
                    registros_agrupados[caja_nombre] = []
                registros_agrupados[caja_nombre].append(reg)

            # 4. Obtener las cajas para la pestaña Agregar (SIEMPRE se ejecuta)
            cursor3 = conn.cursor(dictionary=True)
            cursor3.callproc('sp_obtener_cajas_por_order', [order_id_int])
            for r in cursor3.stored_results():
                cajas = r.fetchall()
            cursor3.close()

        except Exception as err:
            if conn: conn.rollback()
            print("ERROR MYSQL en modificar_status:", err)
        finally:
            if conn: 
                try:
                    conn.close()
                except:
                    pass
    
    return render_template("admin/modificarStatus.html", 
                           result=result, 
                           id=pedido_id, 
                           status_pos=status_pos, 
                           columns=columns, 
                           zip=zip, 
                           registros_agrupados=registros_agrupados, 
                           cajas=cajas)

