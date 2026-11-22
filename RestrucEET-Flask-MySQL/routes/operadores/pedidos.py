from flask import Blueprint, current_app, flash, render_template, request, jsonify, redirect, url_for
from flask_login import login_required, current_user
from werkzeug.utils import secure_filename
from db.db import conectar_db, sp_uno, sp_todos
from datetime import datetime, timedelta, date
import os
from threading import Thread
from routes.operadores.Operador import allowed_file, obtener_caja_actual, procesar_y_guardar_imagen, safe_fetch_all, safe_fetch_one
from routes.operadores.utils import calcularPuntajeFinal, numeros_clientes_express
import json
from routes.operadores.utils import enviar_correo_alerta_auditoria

operador_pedidos = Blueprint('operador_pedidos', __name__, url_prefix='/operador')
UPLOAD_FOLDER = 'uploads/evidencias'
ALLOWED_EXTENSIONS = {'png', 'jpg', 'jpeg'}

@operador_pedidos.route('/pedidos', methods=['GET', 'POST'])
@login_required
def operador_ver_pedidos():
    # 1. Declarar vacías al inicio
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 🔵 POST → aprobar solicitud (Procesado de Admin)
        if request.method == 'POST':
            data = request.get_json()
            solicitud_id_int = int(data.get('solicitud_id'))
            admin_id_int = int(current_user.real_id)
            decision_str = str(data.get('tipo_decision', 'cambio_status'))
            
            # Obtenemos el comentario del JSON o asignamos uno por defecto
            comentario_input = data.get('comentario')
            comentario = comentario_input if comentario_input and comentario_input.strip() else "Aprobado"

            cursor.callproc('sp_aprobar_solicitud_status', [
                solicitud_id_int, 
                admin_id_int, 
                decision_str, 
                comentario
            ])
            conn.commit()
            
            return jsonify({"success": True})

        # 🟢 GET → mostrar pedidos al operador
        
        # 1. Averiguar el área y sucursal del operador que acaba de iniciar sesión
        res_area = sp_uno(cursor, 'sp_obtener_datos_operador', [current_user.real_id])
        
        area_del_operador = res_area['area_asignada'] if res_area and res_area.get('area_asignada') else 'Ambas'
        sucursal_del_operador = res_area['sucursal'] if res_area and res_area.get('sucursal') else 'Guadalajara'

        # 2. Llamar al SP pasándole el área y la sucursal correspondiente
        cursor.callproc('sp_operador_ver_pedidos_resumen', [area_del_operador, sucursal_del_operador,
                                                              json.dumps(sorted(numeros_clientes_express()))])
        pedidos = []
        for r in cursor.stored_results():
            pedidos = r.fetchall()

        # Definimos la fecha de hace dos semanas
        limite_dos_semanas = datetime.now() - timedelta(days=7)

        for p in pedidos:
            current_order_id = p['order_id']
            
            # --- NUEVA LÓGICA: IDENTIFICAR SI ES ANTIGUO ---
            fecha_ped = p.get('fecha_pedido')
            p['es_antiguo'] = False # Por defecto no es antiguo
            
            if fecha_ped:
                # 1. Si la base de datos lo devuelve como texto (string), lo convertimos
                if isinstance(fecha_ped, str):
                    try:
                        # Limpiamos el texto por si trae milisegundos y lo convertimos a datetime
                        fecha_texto = fecha_ped.split('.')[0] 
                        fecha_ped = datetime.strptime(fecha_texto, '%Y-%m-%d %H:%M:%S')
                    except ValueError:
                        pass # Si falla el formato, lo ignoramos para no romper el sistema
                
                # 2. Comparamos las fechas
                if isinstance(fecha_ped, datetime):
                    if fecha_ped < limite_dos_semanas:
                        p['es_antiguo'] = True
                elif isinstance(fecha_ped, date):
                    if fecha_ped < limite_dos_semanas.date():
                        p['es_antiguo'] = True

            # Verificación de autorizaciones de resurtido/cierre
            cursor.callproc('sp_verificar_solicitud_aprobada', [current_order_id])
            
            p['esta_autorizado'] = False
            p['tipo_permiso'] = None 
            
            for result in cursor.stored_results():
                res = result.fetchone()
                if res:
                    p['esta_autorizado'] = True
                    p['tipo_permiso'] = res.get('tipo_permiso')
        
        # BORRAMOS LOS CLOSE() QUE ESTABAN AQUÍ

        return render_template('operadores/operadorMenu.html', pedidos=pedidos)

    except Exception as err:
        # ¡NUEVO! Deshacer cambios en la base de datos si ocurre un error durante el POST
        if conn: conn.rollback() 
        current_app.logger.error(f"Error cargando pedidos de operador: {err}")
        return "Ocurrió un error al cargar la información.", 500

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
    
# Ruta para el Cierre Express (Todo en uno: Fotos y Peso)
@operador_pedidos.route('/api/cierre_express', methods=['GET', 'POST'])
@login_required
def cierre_express():
    order_id = request.values.get('order_id')
    orden_surtido = request.values.get('orden_surtido')

    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        if request.method == 'POST':
            action_type = request.form.get('action_type', 'finalizar') # Identificamos qué botón presionó
            peso_real = request.form.get('peso_real')
            fotos_antes = request.files.getlist('fotos_antes')
            fotos_despues = request.files.getlist('fotos_despues')
            operador_id = current_user.real_id
            
            cursor.callproc('sp_obtener_caja_para_pesaje', [order_id])
            res_caja = safe_fetch_one(cursor)
            id_pedido_caja = res_caja['id'] if res_caja else None

            carpeta_antes = os.path.join(UPLOAD_FOLDER, f'order_{order_id}', 'antes_peso')
            carpeta_despues = os.path.join(UPLOAD_FOLDER, f'order_{order_id}', 'despues_peso')
            os.makedirs(carpeta_antes, exist_ok=True)
            os.makedirs(carpeta_despues, exist_ok=True)

            # Guardar fotos (Solo las que contengan un archivo válido)
            for file in fotos_antes:
                if file and allowed_file(file.filename):
                    ext = file.filename.rsplit('.', 1)[1].lower()
                    nombre = f"antes_{datetime.now().strftime('%Y%m%d_%H%M%S_%f')}.{ext}"
                    ruta = os.path.join(carpeta_antes, secure_filename(nombre))
                    procesar_y_guardar_imagen(file, ruta)
                    cursor.callproc('sp_insertar_evidencia', (order_id, ruta, 'ANTES_PESO', operador_id))

            for file in fotos_despues:
                if file and allowed_file(file.filename):
                    ext = file.filename.rsplit('.', 1)[1].lower()
                    nombre = f"despues_{datetime.now().strftime('%Y%m%d_%H%M%S_%f')}.{ext}"
                    ruta = os.path.join(carpeta_despues, secure_filename(nombre))
                    procesar_y_guardar_imagen(file, ruta)
                    cursor.callproc('sp_insertar_evidencia', (order_id, ruta, 'DESPUES_PESO', operador_id))

            # Si el operador SOLO quería guardar las fotos parciales, nos detenemos aquí
            if action_type == 'guardar_fotos':
                if not any(f for f in fotos_antes if f.filename) and not any(f for f in fotos_despues if f.filename):
                    flash("No seleccionaste ninguna foto nueva para guardar.", "warning")
                else:
                    conn.commit()
                    flash("📸 Fotos parciales guardadas en el expediente. Puedes continuar cuando estés listo.", "info")
                return redirect(url_for('operador_pedidos.cierre_express', order_id=order_id, orden_surtido=orden_surtido))

            # --- LÓGICA DE FINALIZACIÓN ---
            tiene_antes = sp_uno(cursor, 'sp_contar_evidencias_pedido', [order_id, 'ANTES_PESO'])['total']
            tiene_despues = sp_uno(cursor, 'sp_contar_evidencias_pedido', [order_id, 'DESPUES_PESO'])['total']

            if tiene_antes == 0:
                flash("❌ Faltan las fotos del producto empacado (ANTES del cierre).", "danger")
                return redirect(url_for('operador_pedidos.cierre_express', order_id=order_id, orden_surtido=orden_surtido))
            if tiene_despues == 0:
                flash("❌ Faltan las fotos de la caja cerrada (DESPUÉS del cierre).", "danger")
                return redirect(url_for('operador_pedidos.cierre_express', order_id=order_id, orden_surtido=orden_surtido))

            if not peso_real:
                flash("❌ Falta ingresar el peso exacto en la báscula.", "danger")
                return redirect(url_for('operador_pedidos.cierre_express', order_id=order_id, orden_surtido=orden_surtido))

            if id_pedido_caja and peso_real:
                cursor.callproc('sp_validar_peso_caja_individual', [int(id_pedido_caja), peso_real])
                resultado_peso = safe_fetch_one(cursor)

                if not resultado_peso or resultado_peso.get('resultado') != 'OK':
                    conn.rollback()
                    flash(f"❌ Error en báscula: Ingresaste {peso_real} kg, pero el sistema espera otro peso.", "danger")
                    return redirect(url_for('operador_pedidos.cierre_express', order_id=order_id, orden_surtido=orden_surtido))

                cursor.callproc('sp_cambiar_estado_a_validada', [int(id_pedido_caja)])

            cursor.callproc('sp_gestionar_cajas_surtido', [order_id])
            cursor.callproc('sp_finalizar_pedido', [order_id, operador_id])
            
            conn.commit()
            flash(f"⚡ Pedido Express #{orden_surtido} finalizado y empaquetado correctamente.", "success")
            return redirect(url_for('operador.operador_menu'))

        # LÓGICA GET: MOSTRAR LA PANTALLA
        peso_esperado = None
        es_pallet = 0
        fotos_antes_previas = []
        fotos_despues_previas = []
        
        try:
            # EXTRAER FOTOS PREVIAS
            todas_fotos = sp_todos(cursor, 'sp_listar_evidencias_pedido',
                                   [order_id, 'ANTES_PESO,DESPUES_PESO', None])
            if todas_fotos:
                fotos_antes_previas = [f for f in todas_fotos if f['tipo'] == 'ANTES_PESO']
                fotos_despues_previas = [f for f in todas_fotos if f['tipo'] == 'DESPUES_PESO']

            cursor.callproc('sp_obtener_caja_para_pesaje', [order_id])
            res_caja = safe_fetch_one(cursor)
            id_pedido_caja = res_caja['id'] if res_caja else None
            
            if id_pedido_caja:
                cursor.callproc('sp_info_caja_actual', [id_pedido_caja])
                info_caja = safe_fetch_one(cursor)
                if info_caja:
                    es_pallet = info_caja.get('es_pallet', 0)
                    
                cursor.callproc('sp_obtener_caja_detalle_completo', [id_pedido_caja])
                detalle_caja = safe_fetch_one(cursor)
                
                if detalle_caja:
                    id_catalogo = detalle_caja.get('id_catalogo_caja')
                    cursor.callproc('sp_peso_items_caja', [id_pedido_caja])
                    peso_items = float(safe_fetch_one(cursor)['p_peso_items'])
                    
                    peso_vacia = 0.0
                    if id_catalogo:
                        cursor.callproc('sp_peso_caja_vacia', [id_catalogo])
                        peso_vacia = float(safe_fetch_one(cursor)['p_peso_caja'])
                    
                    peso_esperado = peso_items + peso_vacia
                    
        except Exception as e:
            print(f"Error al calcular peso express: {e}")

        return render_template('operadores/cierreExpress.html', 
                               order_id=order_id, 
                               orden_surtido=orden_surtido, 
                               peso_esperado=peso_esperado, 
                               es_pallet=es_pallet,
                               fotos_antes_previas=fotos_antes_previas,
                               fotos_despues_previas=fotos_despues_previas)

    except Exception as e:
        if conn: conn.rollback()
        flash(f"Error en cierre express: {str(e)}", "danger")
        return redirect(url_for('operador_pedidos.cierre_express', order_id=order_id, orden_surtido=orden_surtido))

    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
                cursor.close()
            except: pass
        if conn: 
            try:
                conn.close()
            except: pass
    
# Ruta para buscar pedido por orden de surtido
@operador_pedidos.route('/api/lookup_pedido', methods=['GET', 'POST'])
@login_required
def lookup_pedido():
    orden_surtido = None
    result1 = None
    upc_error = None
    upc_valido = None

    if request.method == "POST":
        orden_surtido = request.form.get('orden_surtido') or request.form.get('orden_surtido1')
        order_id_input = request.form.get('order_id')
        upc_scan = request.form.get('upc')
        operador_id = current_user.real_id

        # 1. Declarar vacías al inicio
        conn = None
        cursor = None

        try:
            conn = conectar_db()
            cursor = conn.cursor(dictionary=True) 

            if orden_surtido:
                cursor.callproc('sp_buscar_pedido_orden_surtido', [orden_surtido])
                for r in cursor.stored_results():
                    result1 = r.fetchall()

                if result1:
                    pedido_data = result1[0]
                    status_db = pedido_data['status'].strip().lower()
                    order_id_found = pedido_data['id']
                    
                    operador_asignado = pedido_data.get('id_operador')

                    try:
                        operador_asignado_limpio = int(operador_asignado) if operador_asignado else None
                        operador_id_limpio = int(operador_id)
                    except ValueError:
                         operador_asignado_limpio = None
                         operador_id_limpio = None

                    # 🚨 1. OBTENER EL ÁREA DEL OPERADOR QUE DIO CLIC
                    res_area = sp_uno(cursor, 'sp_obtener_datos_operador', [operador_id])
                    area_del_operador = str(res_area['area_asignada']).strip().lower() if res_area and res_area.get('area_asignada') else 'ambas'

                    # --- CAMBIO APLICADO: Calculamos el flujo AQUÍ para que exista en toda la función ---
                    es_flujo_express = False
                    if area_del_operador == 'e-commerce':
                        es_flujo_express = True
                    elif area_del_operador == 'general':
                        es_flujo_express = False
                    else: 
                        numero_cliente_db = str(pedido_data.get('numero_cliente', '')).strip().lstrip('0')
                        cliente_db = str(pedido_data.get('cliente', '')).strip().lower()
                        if (numero_cliente_db in numeros_clientes_express() or 
                            'amazon' in cliente_db or 
                            'mercado' in cliente_db or 
                            'shopify' in cliente_db):
                            es_flujo_express = True
                    # --------------------------------------------------------------------------------------

                    # 🚨 2. BLOQUEO DE DUEÑO: Si está en curso y NO eres tú, te bloquea.
                    if status_db in ('en curso', 'surtido parcial') and operador_asignado_limpio is not None and operador_asignado_limpio != operador_id_limpio:
                        upc_error = "Este pedido ya está en curso y solo el operador que lo inició puede retomarlo."
                    else:
                        cursor.callproc('sp_contar_cajas_por_orden', [order_id_found])
                        tiene_cajas = 0
                        for r in cursor.stored_results():
                            res_cajas = r.fetchone()
                            tiene_cajas = res_cajas['total'] if res_cajas else 0

                        # FLUJO A: Si es nuevo (Pendiente) y no tiene cajas
                        if tiene_cajas == 0 and status_db not in ('surtido', 'cancelado', 'entregado'):
                            
                            # Ahora usamos la variable es_flujo_express sin problemas
                            if es_flujo_express:
                                # Creamos el plan de empaque "Modo Libre" automáticamente (Express)
                                cursor.callproc('sp_obtener_productos_para_cubicaje', [order_id_found])
                                productos_db = []
                                for r in cursor.stored_results():
                                    productos_db = r.fetchall()
                                
                                total_piezas_pedido = sum(p['amount'] for p in productos_db)
                                
                                cursor.callproc('sp_crear_master_box', [order_id_found, f"Plan Express orden {orden_surtido}"])
                                res_master = safe_fetch_one(cursor)
                                master_id = res_master['last_id'] if res_master else None
                                
                                cursor.callproc('sp_insertar_bulto_surtido', [order_id_found, orden_surtido, master_id, None, 1, total_piezas_pedido, 0.0, 0, 1, None])
                                res_bulto = safe_fetch_one(cursor)
                                id_bulto_fisico = res_bulto['id_bulto'] if res_bulto else None
                                
                                cursor.callproc('sp_vincular_todas_las_filas_modo_libre', [id_bulto_fisico, master_id, order_id_found])
                                cursor.callproc('sp_actualizar_operador', [operador_id, orden_surtido])
                                
                                conn.commit()
                                return redirect(url_for('operador.insert_new_series', order_id=order_id_found, orden_surtido1=orden_surtido))
                            
                            else:
                                return redirect(url_for('operador.configurar_cajas', order_id=order_id_found, orden_surtido=orden_surtido))

                        # FLUJO B: Si ya está terminado, ir a la vista de estado final
                        if status_db in ('surtido', 'cancelado', 'entregado'):
                            return redirect(url_for('operador_pedidos.pedido_estado', orden_surtido=orden_surtido))

                        # FLUJO C: Si ya tiene cajas y está en curso, actualizamos y RETOMAMOS el progreso
                        if status_db in ('pendiente', 'en curso', 'surtido parcial'):
                            cursor.callproc('sp_actualizar_operador', [operador_id, orden_surtido])
                            conn.commit()
                            
                            if tiene_cajas > 0:
                                # --- VERIFICACIÓN SECUENCIAL DE VISTAS (PASO A PASO) ---
                                
                                # 1. ¿Aún quedan artículos o series por escanear?
                                cursor.callproc('sp_faltantes_pedido', [order_id_found])
                                res_faltantes = safe_fetch_one(cursor)
                                faltantes = res_faltantes['faltantes'] if res_faltantes else 0

                                cursor.callproc('sp_obtener_cajas_pendientes', [order_id_found])
                                res_pend = safe_fetch_one(cursor)
                                cajas_pendientes = res_pend['pendientes'] if res_pend else 0

                                # Si todavía le falta escanear, regresa directo a la pantalla de escaneo
                                if faltantes > 0 or cajas_pendientes > 0:
                                    return redirect(url_for('operador.insert_new_series', order_id=order_id_found, orden_surtido1=orden_surtido))

                                # 2. Si ya terminó de escanear: ¿Ya subió las primeras evidencias (Fotos Antes de Peso)?
                                # Buscamos si existen registros de fotos del tipo 'antes_peso' para esta orden
                                res_fotos = sp_uno(cursor, 'sp_contar_evidencias_pedido', [order_id_found, 'ANTES_PESO'])
                                tiene_fotos_iniciales = res_fotos['total'] if res_fotos else 0

                                # Si no ha tomado las fotos iniciales, lo mandamos a Subir Evidencias
                                if tiene_fotos_iniciales == 0:
                                    return redirect(url_for('operador.subir_evidencia', order_id=order_id_found, order_surtido=orden_surtido))

                                # 3. ¿Ya se validó el peso y el estado de TODAS las cajas?
                                # Buscamos si existe alguna caja que SÍ tenga productos adentro y NO esté 'VALIDADA'
                                res_estado = sp_uno(cursor, 'sp_contar_cajas_no_validadas', [order_id_found])
                                cajas_no_validadas = res_estado['no_validadas'] if res_estado else 0

                                # Si queda al menos una caja llena sin validar, lo regresamos a la báscula
                                if cajas_no_validadas > 0:
                                    return redirect(url_for('operador.validar_master_box_html', order_id=order_id_found, orden_surtido=orden_surtido))

                                # 4. Si ya escaneó TODO, tomó fotos iniciales, y TODAS sus cajas llenas están en 'VALIDADA':
                                # Lo mandamos directamente a las evidencias finales (¡Adiós limbo!).
                                if es_flujo_express:
                                    return redirect(url_for('operador_pedidos.cierre_express', order_id=order_id_found, orden_surtido=orden_surtido))
                                else:
                                    return redirect(url_for('operador.subir_evidencia_despues', order_id=order_id_found, order_surtido=orden_surtido))

            # VALIDACIÓN DE UPC
            if upc_scan and order_id_input:
                caja_actual = obtener_caja_actual(order_id_input)
                
                if caja_actual:
                    cursor.callproc('sp_validar_UPC_en_caja', [caja_actual['id'], upc_scan])
                    for r in cursor.stored_results():
                        res_val = r.fetchone()
                        upc_valido = res_val['valido'] if res_val else 0

                    if upc_valido == 1:
                        # Borramos los close()
                        return redirect(url_for('operador.insert_new_series', 
                                                order_id=order_id_input, 
                                                upc=upc_scan, 
                                                orden_surtido1=orden_surtido))
                    else:
                        upc_error = f"El UPC {upc_scan} no pertenece a los productos asignados a este pedido."
                else:
                    upc_error = "No se encontró una unidad física abierta para procesar este escaneo."

        except Exception as e:
            if conn: conn.rollback() # Prevenir datos basura en caso de error
            flash(f"Error en la búsqueda del pedido: {str(e)}", "danger")
            return redirect(url_for('operador_pedidos.operador_ver_pedidos'))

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

    if upc_error:
        flash(upc_error, "danger")

    return redirect(url_for('operador_pedidos.operador_ver_pedidos'))

# Ruta que manda la información del pedido dependiendo de su estado
@operador_pedidos.route('/api/pedido_estado', methods=['GET', 'POST'])
@login_required
def pedido_estado():
    orden_surtido = request.args.get('orden_surtido')
    result1 = result2 = registros = incidencias = incidencias1 = None
    columns1 = columns2 = None
    status_orden = None
    solicitud_aprobada = False
    order_id = None # Lo inicializamos vacío por si ocurre un error antes de asignarlo
    
    # 1. Declarar vacías al inicio
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor()

        # Info principal de la orden
        cursor.callproc('sp_buscar_pedido_orden_surtido', [orden_surtido])
        for r in cursor.stored_results():
            columns1 = r.column_names
            result1 = r.fetchall()

        if not result1:
            # 🚨 ¡Magia! Solo retornamos. El finally se encarga de cerrar.
            return redirect(url_for('operador.operador_menu'))

        status_orden = result1[0][columns1.index('status')].strip().lower()
        order_id = result1[0][columns1.index('id')]   

        # Contenido del pedido
        cursor.callproc('sp_mostrar_contenido_pedido', [orden_surtido])
        for r in cursor.stored_results():
            columns2 = r.column_names
            result2 = r.fetchall()

        # Registros (para surtido y parcial)
        if status_orden in ("surtido", "surtido parcial"):
            cursor.callproc('sp_obtener_todos_registros', [order_id])
            for r in cursor.stored_results():
                registros = r.fetchall()

        # Incidencias SOLO si es surtido parcial o cancelado
        if status_orden in ("surtido parcial", "cancelado"):
            cursor.callproc('sp_obtener_incidencias_pedido', [order_id])
            for r in cursor.stored_results():
                incidencias = r.fetchall()
        
            cursor.callproc('sp_obtener_incidencias_producto', [order_id])
            for r in cursor.stored_results():
                incidencias1 = r.fetchall()

        # Verificar si hay solicitud de resurtido aprobada
        cursor.callproc('sp_verificar_solicitud_aprobada', [order_id])
        for r in cursor.stored_results():
            res = r.fetchone() # Usamos fetchone para obtener la primera fila
            if res:
                solicitud_aprobada = True

        # BORRAMOS LOS CLOSE() QUE ESTABAN AQUÍ EN MEDIO

        # Pasar solicitud_aprobada al template
        return render_template(
            "operadores/pedidoEstado.html",
            order_id=order_id,
            orden_surtido=orden_surtido,
            status_orden=status_orden,
            result1=result1,
            columns1=columns1,
            result2=result2,
            columns2=columns2,
            registros=registros,
            incidencias=incidencias,
            incidencias1=incidencias1,
            solicitud_aprobada=solicitud_aprobada,
            zip=zip
        )

    except Exception as err:
        # Cambié "mysql.connector.Error" por "Exception" para que atrape CUALQUIER error
        if conn: conn.rollback()
        return jsonify({"error": str(err)}), 500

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


# Ruta para finalizar el pedido una vez que todas las cajas han sido validadas
@operador_pedidos.route("/api/finalizar_pedido", methods=['POST'])
@login_required
def finalizar_pedido():
    order_id = request.form.get('order_id')
    operador_id = current_user.real_id
    
    # 1. Declarar variables de conexión vacías al inicio
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # A. Si el operador olvidó cerrar la última caja, la cerramos automáticamente 
        cursor.callproc('sp_gestionar_cajas_surtido', (order_id,))
        
        # B. Finalizar el pedido (cambio de estatus, logs, etc.)
        cursor.callproc(
            'sp_finalizar_pedido',
            [order_id, operador_id]
        )

        # 2. UN SOLO COMMIT: Si AMBOS procedimientos fueron exitosos, guardamos.
        conn.commit()
        # -------------------------------------------------------------------
        # 3. CÁLCULO DE PUNTAJE (Justo después del commit exitoso)
        # -------------------------------------------------------------------
        try:
            current_app.logger.info(f"Intentando calcular puntaje para pedido {order_id} y operador {operador_id}...")
            calcularPuntajeFinal(order_id, operador_id)
        except Exception as e_puntaje:
            # Si el puntaje falla, registramos el error pero NO detenemos el flujo,
            # porque el pedido ya se guardó correctamente.
            current_app.logger.warning(f"Pedido {order_id} finalizado, pero falló el cálculo de puntaje: {str(e_puntaje)}")
        # -------------------------------------------------------------------

        flash("Pedido finalizado correctamente y evidencias guardadas.", "success")
        return redirect(url_for('operador.operador_menu'))

    except Exception as e:
        # 🚨 ROLLBACK: Si algo falló (ej. el SP de finalizar dio error), 
        # no cerramos las cajas para que el operador pueda revisar qué pasó.
        if conn:
            conn.rollback()
        current_app.logger.error(f"Error finalizando pedido {order_id}: {str(e)}")
        return f"Error finalizando pedido: {str(e)}", 500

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

# Ruta para la nueva pantalla de Auditoría de Surtido (Versión Formulario)
@operador_pedidos.route('/auditoria/<orden_surtido>', methods=['GET'])
@login_required
def auditoria_pedido(orden_surtido):
    # 1. Declarar variables de conexión vacías al inicio
    conn = None
    cursor = None
    
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 1. Obtener la ID real del pedido usando la orden de surtido
        cursor.callproc('sp_buscar_pedido_orden_surtido', [orden_surtido])
        pedido_db = safe_fetch_one(cursor)
        
        if not pedido_db:
            # El finally se encargará de cerrar la conexión antes del redirect
            flash("No se encontró el pedido.", "danger")
            return redirect(url_for('operador_pedidos.operador_ver_pedidos'))
            
        order_id = pedido_db['id']

        # 2. Obtener los productos (solo para mostrarlos como referencia)
        cursor.callproc('sp_obtener_productos_para_cubicaje', [order_id])
        productos = safe_fetch_all(cursor)

        # 3. Obtener la lista de todos los operadores para el desplegable
        auditores = sp_todos(cursor, 'sp_listar_nombres_operadores')

        # BORRAMOS LOS CLOSE() DE AQUÍ
        
        # Calcular el total de piezas esperadas (Lógica de Python)
        total_piezas = sum(p['amount'] for p in productos)

        return render_template('operadores/auditoriaPedido.html', 
                               orden_surtido=orden_surtido, 
                               order_id=order_id, 
                               productos=productos,
                               total_piezas=total_piezas,
                               auditores=auditores)

    except Exception as e:
        current_app.logger.error(f"Error cargando auditoría para {orden_surtido}: {e}")
        flash(f"Error al cargar la auditoría: {str(e)}", "danger")
        return redirect(url_for('operador_pedidos.operador_ver_pedidos'))
        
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

@operador_pedidos.route('/api/procesar_auditoria', methods=['POST'])
@login_required
def procesar_auditoria():
    order_id = request.form.get('order_id')
    orden_surtido = request.form.get('orden_surtido')
    auditor_nombre = request.form.get('auditor_nombre')
    motivo_modificacion = request.form.get('motivo_modificacion')
    
    content_ids = request.form.getlist('content_id')

    conn = None
    cursor = None

    try:
        conn = conectar_db()
        # Aseguramos que devuelva diccionario para acceder por nombre de columna
        cursor = conn.cursor(dictionary=True)

        # 1. Snapshot: Registramos en BD el motivo de la auditoría
        if motivo_modificacion and motivo_modificacion.strip() != "":
            id_usuario = current_user.real_id
            cursor.callproc('sp_registrar_modificacion_auditoria', [order_id, id_usuario, motivo_modificacion])
            for _r in cursor.stored_results(): _r.fetchall()

        # NUEVO: Lista para recopilar los productos que sufrieron modificaciones
        lista_cambios = []

        # 2. Guardar los ajustes de cantidad
        for cid in content_ids:
            nueva_cantidad = request.form.get(f'amount_{cid}')
            if nueva_cantidad is not None:
                try:
                    nueva_cantidad = int(nueva_cantidad)
                except:
                    continue 
                
                if nueva_cantidad < 0:
                    nueva_cantidad = 0

                # 🔍 Extraemos la cantidad original ANTES de hacer el Update
                producto_db = sp_uno(cursor, 'sp_obtener_content_por_id', [cid])

                if producto_db:
                    cantidad_antes = producto_db['amount']
                    
                    # Si la cantidad física es menor, la agregamos a la lista de cambios
                    if nueva_cantidad < cantidad_antes:
                        lista_cambios.append({
                            'sku': producto_db['product_sku'],
                            'descripcion': producto_db['description'],
                            'antes': cantidad_antes,
                            'despues': nueva_cantidad
                        })

                # Ejecutamos la modificación final
                if nueva_cantidad == 0:
                    sp_todos(cursor, 'sp_eliminar_content', [cid])
                else:
                    sp_todos(cursor, 'sp_ajustar_cantidad_content', [cid, nueva_cantidad])

        # 3. MARCAR EL PEDIDO COMO AUDITADO
        sp_todos(cursor, 'sp_marcar_pedido_auditado', [order_id, auditor_nombre])

        conn.commit()
        
        # GUARDAMOS TODOS LOS CAMBIOS EN BD
        conn.commit()
        
        # ✉️ 4. ENVIAR CORREO (Cruce a prueba de fallos por numero_cliente)
        if motivo_modificacion and motivo_modificacion.strip() != "" and len(lista_cambios) > 0:
            
            # Usamos TRIM para borrar espacios invisibles y LEADING '0' para ignorar los ceros
            # Así ' 00183 ', '00183' y '183' serán exactamente lo mismo para el sistema.
            res_correo = sp_uno(cursor, 'sp_obtener_correo_vendedor_pedido', [order_id])
            
            # Si encuentra al vendedor le envía el correo, si no, usa el general
            correo_destino = res_correo['correo_vendedor'] if res_correo else "admin_general@tuempresa.com"

            html_armado = render_template(
                'correos/alerta_auditoria.html',
                orden_surtido=orden_surtido,
                auditor_nombre=auditor_nombre,
                motivo=motivo_modificacion,
                lista_cambios=lista_cambios,
                fecha_reporte=datetime.now().strftime('%d/%m/%Y %H:%M'),
                anio_actual=datetime.now().year
            )

            # Enviamos la tarea al hilo con el correo del vendedor
            Thread(
                target=enviar_correo_alerta_auditoria, 
                args=(orden_surtido, html_armado, correo_destino)
            ).start()

        flash(f"Auditoría validada correctamente por {auditor_nombre}.", "success")
        return redirect(url_for('operador.operador_menu'))

    except Exception as e:
        if conn:
            conn.rollback()
        current_app.logger.error(f"Error procesando auditoría (Pedido {order_id}): {e}")
        flash(f"Ocurrió un error al guardar la auditoría: {str(e)}", "danger")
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

# Ruta para ajustar el tiempo del reloj (Pausa de emergencia)
@operador_pedidos.route('/api/ajustar_tiempo_reloj', methods=['POST'])
@login_required
def ajustar_tiempo_reloj():
    try:
        order_id = int(request.form.get('order_id'))
        segundos_muertos = int(request.form.get('segundos', 0))

        if segundos_muertos > 0:
            conn = conectar_db()
            cursor = conn.cursor()
            
            # MAGIA ACTUALIZADA: Ajustamos la hora de inicio Y sumamos el tiempo perdido a la alcancía
            sp_todos(cursor, 'sp_sumar_tiempo_pausado', [order_id, int(segundos_muertos)])
            
            conn.commit()
            cursor.close()
            conn.close()

        return jsonify({"status": "success"})
    except Exception as e:
        current_app.logger.error(f"Error al pausar reloj: {str(e)}")
        return jsonify({"status": "error", "message": str(e)}), 500
    
@operador_pedidos.route('/api/crear_subcaja_libre', methods=['POST'])
@login_required
def crear_subcaja_libre():
    def safe_int(val, default=None):
        if val in [None, 'None', '', 'null']: return default
        try: return int(val)
        except: return default

    conn = None
    cursor = None
    order_id = safe_int(request.form.get('order_id'))
    orden_surtido = request.form.get('orden_surtido')
    id_pallet_padre = safe_int(request.form.get('id_pallet_padre'))

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        cursor.callproc('sp_info_caja_actual', [id_pallet_padre])
        info_pallet = safe_fetch_one(cursor)
        
        if not info_pallet or 'id_caja_master' not in info_pallet:
            flash("❌ Error: Falta columna 'id_caja_master' en la BD.", "danger")
            return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido))

        id_master = safe_int(info_pallet.get('id_caja_master'))
        
        # 💡 CAMBIO AQUÍ: Le pasamos [order_id, 0] porque una sub-caja SIEMPRE es una caja (0)
        # Esto busca el último número de caja registrado para no saltarse el conteo.
        cursor.callproc('sp_obtener_ultima_caja', [order_id, 0])
        info_ultima = safe_fetch_one(cursor)
        siguiente_numero = safe_int(info_ultima['numero_caja'], 0) + 1 if info_ultima else 1

        cursor.callproc('sp_faltantes_pedido', (order_id,))
        res_faltantes = safe_fetch_one(cursor)
        faltantes = safe_int(res_faltantes['faltantes'], 0) if res_faltantes else 0

        if faltantes > 0:
            # Aquí el 0 en la octava posición ya indica que es una caja, esto está correcto.
            cursor.callproc('sp_insertar_bulto_surtido', [
                order_id, orden_surtido, id_master, None, 
                siguiente_numero, faltantes, 0.0, 0, 1, id_pallet_padre
            ])
            res_bulto = safe_fetch_one(cursor)
            
            if res_bulto:
                id_subcaja_nueva = res_bulto['id_bulto']
                cursor.callproc('sp_ajustar_content_caja_libre', [id_pallet_padre, id_subcaja_nueva])
            
        conn.commit()
        flash("📦 Sub-Caja iniciada. Escaneando contenido interno...", "success")
        return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido))

    except Exception as e:
        if conn: conn.rollback()
        flash(f"❌ Error del sistema: {str(e)}", "danger")
        return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido))
        
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
            except: pass
        if cursor: cursor.close()
        if conn: conn.close()

# Ruta para subir evidencias rápidas (fotos antes y después del peso)
@operador_pedidos.route('/api/subir_evidencia_rapida', methods=['POST'])
@login_required
def subir_evidencia_rapida():
    order_id = request.form.get('order_id')
    orden_surtido = request.form.get('orden_surtido')
    operador_id = current_user.real_id
    
    # Atrapamos ambas listas de fotos
    fotos_antes = request.files.getlist('fotos_antes')
    fotos_despues = request.files.getlist('fotos_despues')
    
    conn = conectar_db()
    cursor = conn.cursor()
    try:
        fotos_guardadas = 0
        
        # Función interna para procesar y guardar cada lote sin repetir código
        def procesar_lote_fotos(lista_archivos, tipo_evidencia, nombre_carpeta):
            nonlocal fotos_guardadas
            carpeta_order = os.path.join(UPLOAD_FOLDER, f'order_{order_id}', nombre_carpeta)
            os.makedirs(carpeta_order, exist_ok=True)
            
            for file in lista_archivos:
                # Comprobamos que el archivo tenga un nombre válido (que no esté vacío)
                if file and file.filename and allowed_file(file.filename):
                    extension = file.filename.rsplit('.', 1)[1].lower()
                    nombre = f"rapida_{tipo_evidencia.lower()}_{datetime.now().strftime('%Y%m%d_%H%M%S_%f')}.{extension}"
                    ruta = os.path.join(carpeta_order, secure_filename(nombre))
                    
                    procesar_y_guardar_imagen(file, ruta)
                    cursor.callproc('sp_insertar_evidencia', (order_id, ruta, tipo_evidencia, operador_id))
                    fotos_guardadas += 1

        # Procesamos ambos lotes
        procesar_lote_fotos(fotos_antes, 'ANTES_PESO', 'antes_peso')
        procesar_lote_fotos(fotos_despues, 'DESPUES_PESO', 'despues_peso')
                
        conn.commit()
        
        if fotos_guardadas > 0:
            flash(f'✅ {fotos_guardadas} foto(s) guardada(s) correctamente en el expediente.', 'success')
        else:
            flash('No se seleccionaron fotos válidas.', 'warning')
            
    except Exception as e:
        if conn: conn.rollback()
        flash(f'Error al guardar foto rápida: {e}', 'danger')
    finally:
        if cursor:
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: conn.close()
        
    return redirect(url_for('operador.insert_new_series', order_id=order_id, orden_surtido1=orden_surtido))

@operador_pedidos.route('/api/borrar_foto/<int:foto_id>', methods=['POST'])
@login_required
def borrar_foto(foto_id):
    conn = None
    cursor = None
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)
        
        # 1. Obtener la ruta del archivo físico
        foto = sp_uno(cursor, 'sp_obtener_evidencia_por_id', [foto_id, None])
        
        # 2. Borrar la imagen de la carpeta en el servidor
        if foto and foto['ruta_archivo']:
            ruta_fisica = foto['ruta_archivo']
            if os.path.exists(ruta_fisica):
                os.remove(ruta_fisica)
        
        # 3. Borrar el registro de la base de datos
        sp_todos(cursor, 'sp_eliminar_evidencia', [foto_id, None])
        conn.commit()
        
        return jsonify({"success": True})
        
    except Exception as e:
        if conn:
            conn.rollback()
        current_app.logger.error(f"Error al borrar foto {foto_id}: {str(e)}")
        return jsonify({"success": False, "error": str(e)}), 500
        
    finally:
        if cursor:
            try:
                cursor.close()
            except: pass
        if conn:
            try:
                conn.close()
            except: pass