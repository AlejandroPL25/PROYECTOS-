from flask import Blueprint, render_template, request, jsonify, redirect, url_for, flash, send_from_directory
from flask_login import login_required, current_user
from db.db import conectar_db, sp_uno, sp_todos, obtener_sucursal_admin
from routes.extensions import cache
from routes.embarque.tracking import (
    identificar_proveedor, 
    obtener_token_almex, obtener_tracking_almex, mapear_almex,
    obtener_token_estafeta, obtener_tracking_estafeta, mapear_estafeta
)
from concurrent.futures import ThreadPoolExecutor, as_completed
from routes.vendedores.tracking import _obtener_cajas

embarque = Blueprint('embarque', __name__, url_prefix='/admin')
@cache.cached(timeout=30, unless=lambda: request.method == 'POST')

@embarque.route('/api/obtener_operadores', methods=['GET'])
@login_required
def obtener_operadores():
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    operadores = []
    
    try:
        # Mandamos a llamar al nuevo SP que trae a todos los choferes
        cursor.callproc('sp_obtener_choferes')
        
        for r in cursor.stored_results():
            operadores = r.fetchall()
            
        return jsonify(operadores), 200
        
    except Exception as e:
        print(f"Error al obtener choferes: {e}")
        return jsonify([]), 500
        
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

@embarque.route('/logistica', methods=['GET'])
@login_required
def logistica():
    if current_user.sub_rol != 'Logistica':
        flash("No tienes permisos para ver el panel de logística.", "danger")
        return redirect(url_for('admin_bp.admin_menu'))

    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    pedidos = []
    
    try:
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)
        
        cursor.callproc('sp_obtener_pedidos_logistica', [sucursal_del_admin])
        for r in cursor.stored_results():
            pedidos = r.fetchall()
            
    except Exception as e:
        print(f"Error al obtener pedidos de logística: {e}")
        
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: conn.close()
            
    return render_template("embarque/logistica_pedidos.html")


@embarque.route('/logistica_pedidos', methods=['GET'])
@login_required 
def logistica_pedidos():
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True) 
    pedidos = []
    
    try:
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        cursor.callproc('sp_obtener_pedidos_logistica', [sucursal_del_admin])
        for r in cursor.stored_results():
            pedidos = r.fetchall()
            
    except Exception as e:
        print(f"Error al obtener pedidos de logística: {e}")
        
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
                cursor.close()
            except: pass
        if conn: conn.close()
            
    return render_template("embarque/tracking_pedido.html")

@embarque.route('/api/logistica_pedidos_data', methods=['GET'])
@login_required 
def api_logistica_pedidos_data():
    import re
    
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True) 
    pedidos = []
    
    try:
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        cursor.callproc('sp_obtener_pedidos_logistica', [sucursal_del_admin])
        for r in cursor.stored_results():
            for fila in r.fetchall():
                dir_envio = fila.get('direccion_envio') or 'Sin dirección registrada'
                
                # 1. Valores por defecto
                cp = 'Foráneo / Sin CP'
                ciudad = 'Desconocida'
                estado = 'Desconocido'
                
                # 2. Extraemos el CP (Buscamos TODOS los bloques de 5 números y tomamos el ÚLTIMO)
                matches = re.findall(r'\b\d{5}\b', dir_envio)
                if matches:
                    # Tomamos el último elemento de la lista [-1] para evitar confundirlo con números de calle
                    cp = matches[-1] 
                    
                    # 3. Lógica para extraer Ciudad y Estado
                    # Separamos la dirección usando las comas
                    partes = [p.strip() for p in dir_envio.split(',')]
                    
                    # Buscamos en qué posición quedó el fragmento que tiene el CP
                    for i, parte in enumerate(partes):
                        if cp in parte:
                            if i >= 2:
                                # El estándar asume: ..., Ciudad, Estado, C.P. 12345
                                estado = partes[i-1]
                                ciudad = partes[i-2]
                            elif i == 1:
                                # Si la dirección es muy corta (Ej: "Jalisco, C.P. 45140")
                                estado = partes[i-1]
                                ciudad = 'Desconocida'
                            break
                
                pedidos.append({
                    'orden_surtido': fila.get('orden_surtido'),
                    'factura': fila.get('factura') or 'Sin factura',
                    'cliente': fila.get('cliente'),
                    'direccion_envio': dir_envio,
                    'ciudad': ciudad,  
                    'estado': estado, 
                    'fecha_entrega': str(fila.get('fecha_entrega')) if fila.get('fecha_entrega') else '',
                    'finished_at': str(fila.get('finished_at')) if fila.get('finished_at') else '',
                    'cp': cp,
                    'volumen': fila.get('volumen') or 'Sin empaque',
                    'paqueteria_asignada': fila.get('paqueteria_asignada'),
                    'status': fila.get('status') or 'Pendiente'
                })
        
        # NUEVO ORDENAMIENTO: 1° Código Postal, 2° Fecha de Envío, 3° Cliente
        pedidos.sort(key=lambda x: (
            x['cp'], 
            x['fecha_entrega'] if x['fecha_entrega'] else '9999-12-31', 
            x['cliente']
        ))
        
    except Exception as e:
        print(f"Error en API de logística: {e}")
        return jsonify({'error': str(e)}), 500
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass
        
    return jsonify(pedidos)

# 
@embarque.route('/api/asignar_envio', methods=['POST'])
@login_required
def asignar_envio():
    data = request.get_json()
    
    if not data or 'ordenes' not in data:
        return jsonify({"status": "error", "message": "Falta la lista de órdenes"}), 400
        
    ordenes = data.get('ordenes')
    paqueteria = data.get('paqueteria')
    
    # Capturamos el ID del administrador logueado 
    admin_id = current_user.real_id
    
    if not isinstance(ordenes, list) or len(ordenes) == 0:
        return jsonify({"status": "error", "message": "Lista de órdenes inválida"}), 400
    
    conn = conectar_db()
    cursor = None
    try:
        cursor = conn.cursor()
        
        for orden in ordenes:
            orden_str = str(orden).strip()
            
            # Limpiamos asignaciones anteriores para permitir corregir errores de dedo
            sp_todos(cursor, 'sp_eliminar_envio_orden', [orden_str])
            
            # SI ES MODO LOCAL
            if paqueteria == 'local':
                unidades_array = data.get('unidades_locales', [])
                
                for unidad_obj in unidades_array:
                    cursor.callproc('sp_asignar_paqueteria', (
                        orden_str, 
                        'local', 
                        unidad_obj.get('chofer'), 
                        unidad_obj.get('unidad'), 
                        unidad_obj.get('auxiliar1'), 
                        unidad_obj.get('auxiliar2'), 
                        unidad_obj.get('auxiliar3'), 
                        None, # Guía va nula
                        admin_id # <--- Pasamos el ID al Procedimiento Almacenado
                    ))
                    
            # SI ES PAQUETERÍA EXTERNA
            else:
                paq_final = data.get('paqueteria_nombre') if paqueteria == 'otro' else paqueteria
                guia = data.get('guia_rastreo')
                
                cursor.callproc('sp_asignar_paqueteria', (
                    orden_str, 
                    paq_final, 
                    None, # Chofer
                    None, # Unidad
                    None, None, None, # Auxiliares
                    guia,
                    admin_id # Pasamos el ID al Procedimiento Almacenado
                ))
            
        conn.commit()
        return jsonify({"status": "success", "message": "Asignación(es) guardada(s) correctamente"}), 200
        
    except Exception as e:
        print(f"Error SQL en asignar_paqueteria: {e}")
        return jsonify({"status": "error", "message": str(e)}), 500
        
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

@embarque.route('/envios_locales', methods=['GET'])
@login_required
def envios_locales():
    return render_template('embarque/envios_locales.html')

@embarque.route('/api/envios_locales_data', methods=['GET'])
@login_required
def api_envios_locales_data():
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True) 
    envios = []
    
    try:
        # Extraer sucursal
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        # Pasar parámetro
        cursor.callproc('sp_obtener_envios_locales', [sucursal_del_admin])
        for r in cursor.stored_results():
            envios = r.fetchall()
            
    except Exception as e:
        print(f"❌ Error SQL en envíos locales: {e}")
        return jsonify({'status': 'error', 'message': str(e)}), 500
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass
    
    return jsonify({'status': 'success', 'data': envios})

# API PARA EVIDENCIA DE ENTREGA (ÉXITO)
@embarque.route('/api/evidencia_entrega/<int:orden_surtido>', methods=['GET'])
def api_evidencia_entrega(orden_surtido):
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    try:
        # 1. Obtenemos el ID de la orden y la persona que recibió
        order = sp_uno(cursor, 'sp_obtener_pedido_por_orden_surtido', [str(orden_surtido)])
        
        if not order:
            return jsonify({'status': 'error', 'message': 'Orden no encontrada'}), 404
            
        # 2. Buscamos las fotos, EXCLUYENDO las que están marcadas como incidencia
        registros = sp_todos(cursor, 'sp_evidencias_entrega_orden', [order['id']])

        return jsonify({
            'status': 'success', 
            'recibido_por': order['recibido_por'],
            'datos': registros
        })

    except Exception as e:
        print(f"❌ Error en evidencia entrega {orden_surtido}: {e}")
        return jsonify({'status': 'error', 'message': str(e)}), 500
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

# API PARA INCIDENCIAS (PROBLEMAS / COMENTARIOS)
@embarque.route('/api/incidencias_orden/<int:orden_surtido>', methods=['GET'])
def api_incidencias_orden(orden_surtido):
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    try:
        order = sp_uno(cursor, 'sp_obtener_pedido_por_orden_surtido', [str(orden_surtido)])
        if not order:
            return jsonify({'status': 'error', 'message': 'Orden no encontrada'}), 404
            
        # Unimos los textos de incidencias con las FOTOS de incidencia de la otra tabla
        # Textos de incidencia + fotos de incidencia (UNION dentro del SP)
        registros = sp_todos(cursor, 'sp_incidencias_envio_orden', [order['id']])

        return jsonify({'status': 'success', 'datos': registros})

    except Exception as e:
        print(f"❌ Error en incidencias {orden_surtido}: {e}")
        return jsonify({'status': 'error', 'message': str(e)}), 500
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

# Agrega esta ruta en tu archivo embarque.py
@embarque.route('/uploads/<path:filename>')
def serve_uploads(filename):
    # Esto apunta a la carpeta 'uploads' que está en la raíz de tu proyecto
    return send_from_directory('uploads', filename)

@embarque.route('/envios_paqueterias', methods=['GET'])
@login_required
def envios_paqueterias():
    return render_template('embarque/envios_paqueteria.html')

def _consultar_tracking_envio(envio, token_almex, token_estafeta):
    orden_surtido = envio['orden_surtido']
    guias = [g.strip() for g in envio['guia'].split(',') if g.strip()]

    estatus_colectivo = []
    fechas_colectivas = []

    for guia in guias:
        paqueteria, _ = identificar_proveedor(guia)
        estatus_api = None
        fecha_api = None
        
        try:
            if paqueteria == 'almex' and token_almex:
                raw = obtener_tracking_almex(guia, token_almex)
                if raw:
                    _, info = mapear_almex(raw, guia)
                    estatus_api = info.get("descriptionEvent")
                    fecha_api = info.get("dateLastEvent")

            elif paqueteria == 'estafeta' and token_estafeta:
                raw = obtener_tracking_estafeta(guia, token_estafeta)
                if raw:
                    _, info = mapear_estafeta(raw, guia)
                    estatus_api = info.get("descriptionEvent")
                    fecha_api = info.get("dateLastEvent")
        except Exception as e:
            print(f"⚠️ Error consultando tracking de la guía {guia} ({orden_surtido}): {e}")

        if estatus_api:
            estatus_colectivo.append(estatus_api)
        if fecha_api:
            # Limpiamos el formato ISO para inyectarlo limpio en MySQL
            fechas_colectivas.append(fecha_api.replace('T', ' ')[:19])

    if not estatus_colectivo:
        return orden_surtido, None, None

    # Obtenemos la fecha más reciente (la última en ser entregada de todo el bloque)
    fecha_mas_reciente = max(fechas_colectivas) if fechas_colectivas else None

    # 1. Si TODAS las guías dicen "entregado"
    if all(estado == "entregado" for estado in estatus_colectivo):
        return orden_surtido, "entregado", fecha_mas_reciente

    # 2. Si al menos UNA tiene incidencia
    if "incidencia" in estatus_colectivo:
        return orden_surtido, "incidencia", fecha_mas_reciente

    # 3. Si hay alguna en tránsito
    for state in ["en_camino", "en_bodega"]:
        if state in estatus_colectivo:
            return orden_surtido, state, fecha_mas_reciente

    return orden_surtido, estatus_colectivo[0], fecha_mas_reciente


@embarque.route('/api/envios_paqueterias_data', methods=['GET'])
@login_required
def api_envios_paqueterias_data():
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    envios = []

    try:
        # Extraer sucursal
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        # Pasar parámetro
        cursor.callproc('sp_obtener_envios_paqueteria', [sucursal_del_admin])
        for r in cursor.stored_results():
            envios = r.fetchall()

        return jsonify({'status': 'success', 'data': envios})

    except Exception as e:
        print(f"Error en envios paqueterias: {e}")
        return jsonify({'status': 'error', 'message': str(e)}), 500

    finally:
        if cursor:
            try: cursor.close()
            except: pass
        if conn:
            try: conn.close()
            except: pass


@embarque.route('/api/envios_paqueterias_refrescar_tracking', methods=['POST'])
@login_required
def api_envios_paqueterias_refrescar_tracking():
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    envios = []

    try:
        # Extraer sucursal
        sucursal_del_admin = obtener_sucursal_admin(cursor, current_user.real_id)

        # Pasar parámetro
        cursor.callproc('sp_obtener_envios_paqueteria', [sucursal_del_admin])
        for r in cursor.stored_results():
            envios = r.fetchall()

        envios_por_orden = {e['orden_surtido']: e for e in envios}

        # Filtramos solo los envíos que realmente necesitan consultarse:
        # tienen guía y todavía no están marcados como Entregado.
        pendientes = [
            e for e in envios
            if e['estado'] != 'Entregado' and e['guia']
        ]

        cambios = []

        if pendientes:
            # Evaluamos TODAS las guías de los envíos pendientes para solicitar tokens
            necesita_almex = False
            necesita_estafeta = False
            
            for e in pendientes:
                guias = [g.strip() for g in e['guia'].split(',') if g.strip()]
                for g in guias:
                    prov, _ = identificar_proveedor(g)
                    if prov == 'almex': 
                        necesita_almex = True
                    elif prov == 'estafeta': 
                        necesita_estafeta = True

            token_almex = obtener_token_almex() if necesita_almex else None
            token_estafeta = obtener_token_estafeta() if necesita_estafeta else None

            # --- CONSULTAS EN PARALELO ---
            resultados = []
            with ThreadPoolExecutor(max_workers=10) as executor:
                futures = [
                    executor.submit(_consultar_tracking_envio, envio, token_almex, token_estafeta)
                    for envio in pendientes
                ]
                for future in as_completed(futures):
                    resultados.append(future.result())

            # --- ACTUALIZACIÓN DE ESTADOS (esto sí en el hilo principal, secuencial) ---
            ordenes_entregadas = []

            # Desempaquetamos los 3 valores que ahora retorna la función
            for orden_surtido, estatus_api, fecha_api in resultados:
                if not estatus_api:
                    continue

                envio = envios_por_orden.get(orden_surtido)
                if not envio:
                    continue

                nuevo_estado = None
                if estatus_api == "entregado":
                    # Guardamos la tupla con la fecha de la API y la orden
                    ordenes_entregadas.append((fecha_api, orden_surtido))
                    nuevo_estado = 'Entregado'
                elif estatus_api in ["en_camino", "en_bodega", "incidencia"]:
                    nuevo_estado = estatus_api.replace("_", " ").title()

                if nuevo_estado and nuevo_estado != envio['estado']:
                    envio['estado'] = nuevo_estado
                    cambios.append({'orden_surtido': orden_surtido, 'estado': nuevo_estado})

            # Guardamos la fecha de entrega reportada por la paquetería en cada orden
            if ordenes_entregadas:
                cursor_update = conn.cursor()
                # Cada orden con la fecha específica que reportó la paquetería
                for fecha_api, orden_entregada in ordenes_entregadas:
                    sp_todos(cursor_update, 'sp_marcar_orden_entregada',
                             [str(orden_entregada), str(fecha_api) if fecha_api else None])
                conn.commit()
                cursor_update.close()

        return jsonify({'status': 'success', 'cambios': cambios})

    except Exception as e:
        print(f"Error refrescando tracking de paqueterias: {e}")
        return jsonify({'status': 'error', 'message': str(e)}), 500

    finally:
        if cursor:
            try: cursor.close()
            except: pass
        if conn:
            try: conn.close()
            except: pass

# NUEVA RUTA: Sirve para que el modal del botón "Ver Entrega" te muestre las fotos
@embarque.route('/api/evidencias_empaque/<int:orden_surtido>', methods=['GET'])
@login_required
def api_evidencias_empaque(orden_surtido):
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    
    try:
        cursor.callproc('sp_obtener_evidencias_empaque', (orden_surtido,))
        evidencias = []
        for r in cursor.stored_results():
            evidencias = r.fetchall()
        
        # --- CAMBIO AQUÍ: Ahora son listas para soportar múltiples fotos ---
        resultado = {"antes": [], "despues": []}
        
        for ev in evidencias:
            if ev['tipo'] == 'ANTES_PESO':
                resultado['antes'].append(ev['ruta_archivo'])
            elif ev['tipo'] == 'DESPUES_PESO':
                resultado['despues'].append(ev['ruta_archivo'])
                
        return jsonify(resultado), 200
        
    except Exception as e:
        print(f"Error al obtener fotos de empaque: {e}")
        return jsonify({'error': str(e)}), 500
        
    finally:
        if cursor:
            try: cursor.close()
            except: pass
        if conn:
            try: conn.close()
            except: pass

@embarque.route('/api/editar_asignacion_envio', methods=['POST'])
@login_required
def editar_asignacion_envio():
    data = request.get_json()
    
    orden_surtido = data.get('orden_surtido')
    nueva_paqueteria = data.get('paqueteria')
    
    # Capturamos el ID del administrador logueado 
    admin_id = current_user.real_id
    
    if not orden_surtido or not nueva_paqueteria:
        return jsonify({"status": "error", "message": "Datos incompletos"}), 400
        
    conn = conectar_db()
    cursor = None
    try:
        cursor = conn.cursor()
        
        # 1. FASE DE LIMPIEZA (Wipe)
        # Mandamos llamar al nuevo SP para limpiar rastros anteriores
        cursor.callproc('sp_limpiar_asignacion', [orden_surtido])
        
        # Limpiamos el buffer de MySQL (CRÍTICO)
        for _r in cursor.stored_results():
            _r.fetchall()
        
        # 2. FASE DE INSERCIÓN (Replace)
        if nueva_paqueteria == 'local':
            unidades_array = data.get('unidades_locales', [])
            for unidad_obj in unidades_array:
                cursor.callproc('sp_asignar_paqueteria', (
                    orden_surtido, 
                    'local', 
                    unidad_obj.get('chofer'), 
                    unidad_obj.get('unidad'), 
                    unidad_obj.get('auxiliar1'), 
                    unidad_obj.get('auxiliar2'), 
                    unidad_obj.get('auxiliar3'), 
                    None,
                    admin_id # Pasamos el ID al Procedimiento Almacenado
                ))
                
                # Limpiamos el buffer por CADA camión insertado
                for _r in cursor.stored_results():
                    _r.fetchall()
        else:
            paq_final = data.get('paqueteria_nombre') if nueva_paqueteria == 'otro' else nueva_paqueteria
            guia = data.get('guia_rastreo')
            
            cursor.callproc('sp_asignar_paqueteria', (
                orden_surtido, 
                paq_final, 
                None, 
                None, 
                None, None, None, 
                guia,
                admin_id # Pasamos el ID al Procedimiento Almacenado
            ))
            
            # Limpiamos el buffer
            for _r in cursor.stored_results():
                _r.fetchall()
                
        # 3. FASE DE GUARDADO
        conn.commit()
        return jsonify({"status": "success", "message": "Asignación actualizada correctamente"}), 200
        
    except Exception as e:
        # ¡EL SALVAVIDAS! Si algo explota, revertimos el borrado inicial
        if conn:
            conn.rollback()
        print(f"Error al editar asignación: {e}")
        return jsonify({"status": "error", "message": str(e)}), 500
        
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

@embarque.route('/api/contenido_empaque/<int:orden_surtido>', methods=['GET'])
def api_contenido_empaque(orden_surtido):
    conn = conectar_db()
    cursor = conn.cursor(dictionary=True)
    
    try:
        # 1. Buscamos el ID interno de la orden usando el número de orden_surtido
        order = sp_uno(cursor, 'sp_obtener_pedido_por_orden_surtido', [str(orden_surtido)])
        
        if not order:
            return jsonify({'status': 'error', 'message': 'Orden no encontrada'}), 404
            
        order_id = order['id'] # Extraemos el ID interno
        
        # 2. Pasamos el ID interno correcto a la función
        cajas = _obtener_cajas(cursor, order_id)
        
        return jsonify({
            'status': 'success',
            'orden': orden_surtido,
            'cajas': cajas
        }), 200
        
    except Exception as e:
        print(f"❌ Error al obtener contenido de empaque {orden_surtido}: {e}")
        return jsonify({'status': 'error', 'message': str(e)}), 500
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass

@embarque.route('/api/guardar_guias_cajas', methods=['POST'])
@login_required
def guardar_guias_cajas():
    data = request.get_json()
    
    orden_surtido = data.get('orden_surtido')
    asignaciones = data.get('asignaciones', [])
    
    if not asignaciones:
        return jsonify({"status": "error", "message": "No hay asignaciones para guardar"}), 400
        
    conn = conectar_db()
    cursor = None
    
    try:
        cursor = conn.cursor()
        
        # Iteramos sobre el arreglo de asignaciones que nos mandó el JS
        for asig in asignaciones:
            id_caja = asig.get('id_caja')
            guia = asig.get('guia')
            
            if id_caja and guia:
                # Actualizamos la guía directamente en la tabla pedido_cajas_surtido
                sp_todos(cursor, 'sp_asignar_guia_caja', [id_caja, guia])
        
        # Confirmamos los cambios en la BD
        conn.commit()
        return jsonify({"status": "success", "message": "Guías asignadas correctamente"}), 200
        
    except Exception as e:
        if conn:
            conn.rollback() # Si algo falla, revertimos para no dejar datos a medias
        print(f"Error al guardar asignación de guías a cajas: {e}")
        return jsonify({"status": "error", "message": str(e)}), 500
        
    finally:
        if cursor: 
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass