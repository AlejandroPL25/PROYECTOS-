from io import BytesIO
from flask import Blueprint, current_app, make_response, render_template, request, jsonify
from flask_login import current_user, login_required
import qrcode
from db.db import conectar_db, sp_uno, sp_todos
from routes.operadores.utils import url_publica, config_pdfkit
from datetime import datetime
from weasyprint import HTML
from db.db import semaforo_pdf
import json
import base64
import os
import pdfkit
import socket
from routes.extensions import cache
from routes.operadores.Operador import safe_fetch_one
from routes.operadores.Operador import safe_fetch_all

operador_etiquetas = Blueprint('operador_etiquetas', __name__, url_prefix='/operador')
@cache.cached(timeout=30, unless=lambda: request.method == 'POST')
 
 
 #--- Ruta para imprimir el packing slip de una caja específica ---
@operador_etiquetas.route('/imprimir_packing_slip/<int:id_pedido_caja>', methods=['GET'])
@login_required
def imprimir_packing_slip(id_pedido_caja):
    # 1. Declarar variables al inicio
    conn = None
    cursor = None
    
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 🔵 EXTRACCIÓN RÁPIDA DE DATOS
        cursor.callproc('sp_obtener_info_packing_slip', [id_pedido_caja])
        info = safe_fetch_one(cursor)
        
        cursor.callproc('sp_obtener_registros_por_caja_pdf', [id_pedido_caja])
        registros = safe_fetch_all(cursor)
        
        # 2. CERRAMOS LA CONEXIÓN DE UNA VEZ
        # Ya tenemos todo en las variables 'info' y 'registros'. 
        # No necesitamos la BD para generar el PDF.
        cursor.close()
        conn.close()
        conn = None # Para que el finally no intente cerrar algo ya cerrado
        cursor = None

        if not info:
            return "❌ No se encontró la información de la caja.", 404

        # --- Lógica de negocio (Fuera de la conexión a BD) ---
        total_piezas = sum(r['piezas'] for r in registros)
        tipo_letra = "P" if info.get('es_pallet') == 1 else "C"
        numero_formato = str(info['numero_caja']).zfill(2)
        codigo_logistico = f"{info['orden_surtido']}{numero_formato}{tipo_letra}"
        fecha_generacion = datetime.now().strftime("%d/%m/%Y %H:%M:%S")

        # Leemos el nombre de la base de datos (Ej: 'Bolsa Chica', 'Caja Master', etc.)
        nombre_empaque = str(info.get('nombre_caja', '')).lower()
        
        # Asignamos el nombre correcto para la etiqueta
        if info.get('es_pallet') == 1:
            tipo_contenedor = "Pallet"
        elif 'bolsa' in nombre_empaque:
            tipo_contenedor = "Bolsa"
        else:
            tipo_contenedor = "Caja"

        # --- GENERACIÓN DEL PDF ---
        config = config_pdfkit()

        # 💡 NUEVO: Cargar el logo y convertirlo a Base64
        ruta_logo = os.path.join(current_app.root_path, 'static', 'imagenes', 'letraLogo.png') # O 'letralogo.png'
        logo_base64 = ""
        if os.path.exists(ruta_logo):
            with open(ruta_logo, "rb") as img_file:
                logo_base64 = base64.b64encode(img_file.read()).decode('utf-8')

        html_content = render_template(
            'pdf/generadorPDF_caja_individual.html', # (o _dentro.html en la otra ruta)
            orden_surtido=info['orden_surtido'],
            numero_caja=info['numero_caja'],
            tipo_contenedor=tipo_contenedor,
            cliente=info['cliente'],
            operador=info['nombre_operador'],
            direccion_envio=info['direccion_envio'],
            warehouse=info['warehouse'],
            grupo_almacen=info['grupo_almacen'],
            fecha_generacion=fecha_generacion,
            modo_libre=info['modo_libre'],
            total_cajas=info['total_cajas'],
            total_piezas=total_piezas,
            codigo_logistico=codigo_logistico,
            logo_base64=logo_base64  #  NUEVO: Pasamos la imagen a la plantilla
        )

        options = {
            'encoding': 'UTF-8',
            'enable-local-file-access': None,
            'page-size': 'Letter',
            'margin-top': '0.5in',
            'margin-right': '0.5in',
            'margin-bottom': '0.5in',
            'margin-left': '0.5in'
        }

        with semaforo_pdf:
            pdf = pdfkit.from_string(html_content, False, options=options, configuration=config)

        response = make_response(pdf)
        response.headers['Content-Type'] = 'application/pdf'
        response.headers['Content-Disposition'] = (
            f"inline; filename=Etiqueta_{info['numero_caja']}_Orden_{info['orden_surtido']}.pdf"
        )

        return response

    except Exception as e:
        print(f"🔥 Error generando etiqueta: {e}")
        return f"Error: {str(e)}", 500
        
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
    
# --- Ruta para imprimir el packing slip interno de una caja específica ---
@operador_etiquetas.route('/imprimir_packing_slip_dentro/<int:id_pedido_caja>', methods=['GET'])
@login_required
def imprimir_packing_slip_dentro(id_pedido_caja):
    # 1. Declarar variables de conexión al inicio
    conn = None
    cursor = None
    
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 🟢 1. OBTENER LA IP DE LA IMPRESORA DEL OPERADOR LOGUEADO
        operador_id = current_user.real_id 
        
        datos_operador = sp_uno(cursor, 'sp_obtener_datos_operador', [operador_id])
        
        if not datos_operador or not datos_operador['impresora']:
            cursor.close()
            conn.close()
            return jsonify({
                "status": "error", 
                "message": "❌ Tu usuario no tiene una IP de impresora asignada."
            }), 400
            
        ip_impresora = datos_operador['impresora']

        # 🔵 2. EXTRACCIÓN RÁPIDA DE DATOS DE LA CAJA
        cursor.callproc('sp_obtener_info_packing_slip', [id_pedido_caja])
        info = safe_fetch_one(cursor)
        
        # 🛡️ Limpieza de resultados del SP en MySQL
        for _r in cursor.stored_results(): _r.fetchall()

        if not info:
            cursor.close()
            conn.close()
            return jsonify({
                "status": "error", 
                "message": "❌ Error: No se encontró la información de la caja."
            }), 404

        cursor.callproc('sp_obtener_registros_por_caja_pdf', [id_pedido_caja])
        registros = safe_fetch_all(cursor)
        
        # 🛡️ Limpieza de resultados del SP en MySQL
        for _r in cursor.stored_results(): _r.fetchall()

        # 🟢 3. CONTEO DE CAJAS HIJAS DE ESTE CONTENEDOR
        total_hijas = len(sp_todos(cursor, 'sp_listar_cajas_hijas', [id_pedido_caja]))

        # 🔴 4. CERRAR CONEXIÓN DE UNA VEZ (Ya tenemos todo en memoria)
        cursor.close()
        conn.close()
        conn = None 
        cursor = None

        # --- Lógica de negocio (Fuera de la conexión) ---
        tipo_letra = "P" if info.get('es_pallet') == 1 else "C"
        numero_formato = str(info['numero_caja']).zfill(2)
        codigo_logistico = f"{info['orden_surtido']}{numero_formato}{tipo_letra}"
        total_piezas = sum(r['piezas'] for r in registros)
        fecha_generacion = datetime.now().strftime("%d/%m/%Y %H:%M:%S")

        nombre_empaque = str(info.get('nombre_caja', '')).lower()
        
        if info.get('es_pallet') == 1:
            tipo_contenedor = "Pallet"
        elif 'bolsa' in nombre_empaque:
            tipo_contenedor = "Bolsa"
        else:
            tipo_contenedor = "Caja"

        # --- GENERACIÓN DEL PDF ---
        config = config_pdfkit()
        
        ruta_logo = os.path.join(current_app.root_path, 'static', 'imagenes', 'letraLogo.png') 
        logo_base64 = ""
        
        if os.path.exists(ruta_logo):
            with open(ruta_logo, "rb") as img_file:
                logo_base64 = base64.b64encode(img_file.read()).decode('utf-8')

        html_content = render_template(
            'pdf/generadorPDF_caja_individual_dentro.html',
            orden_surtido=info['orden_surtido'],
            numero_caja=info['numero_caja'],
            tipo_contenedor=tipo_contenedor,
            cliente=info['cliente'],
            operador=info['nombre_operador'],
            direccion_envio=info['direccion_envio'],
            warehouse=info['warehouse'],
            grupo_almacen=info['grupo_almacen'],
            fecha_generacion=fecha_generacion,
            modo_libre=info['modo_libre'],
            total_cajas=info['total_cajas'],
            codigo_logistico=codigo_logistico,
            total_piezas=total_piezas,
            registros=registros,
            logo_base64=logo_base64,
            total_hijas=total_hijas  # 🟢 Pasamos total_hijas a la plantilla HTML
        )

        options = {
            'encoding': 'UTF-8',
            'enable-local-file-access': None,
            'page-size': 'Letter',
            'margin-top': '0.5in',
            'margin-right': '0.5in',
            'margin-bottom': '0.5in',
            'margin-left': '0.5in'
        }

        with semaforo_pdf:
            pdf_bytes = pdfkit.from_string(html_content, False, options=options, configuration=config)

        # --- ENVÍO DIRECTO A LA IMPRESORA VÍA SOCKET ---
        PORT = 9100

        try:
            with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
                s.settimeout(5.0) 
                s.connect((ip_impresora, PORT))
                s.sendall(pdf_bytes) 
            
            return jsonify({
                "status": "success", 
                "message": f"Etiqueta interna enviada a la impresora {ip_impresora}."
            }), 200

        except socket.timeout:
            return jsonify({
                "status": "error", 
                "message": f"La impresora {ip_impresora} no responde (Timeout)."
            }), 503
        except socket.error as e:
            return jsonify({
                "status": "error", 
                "message": f"Error de red con la impresora {ip_impresora}: {e}"
            }), 503

    except Exception as e:
        print(f"🔥 Error generando PDF interno: {e}")
        return jsonify({"status": "error", "message": f"Error interno: {str(e)}"}), 500
        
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

# Ruta para reimprimir todas las etiquetas externas de un pedido (Versión Zebra)
@operador_etiquetas.route('/api/reimprimir_etiquetas/externo/<int:order_id>', methods=['GET'])
@login_required
def reimprimir_etiquetas_externo(order_id):
    conn = None
    cursor = None
    
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 🟢 NUEVO: Obtener la IP dinámica de la Zebra asignada a este operador
        operador_id = current_user.real_id   # Ajusta 'id' según cómo guardes el ID en tu sesión
        operador_data = sp_uno(cursor, 'sp_obtener_datos_operador', [operador_id])
        
        # Validamos que el operador exista y tenga una IP registrada
        if not operador_data or not operador_data.get('etiquetadora'):
            cursor.close()
            conn.close()
            return jsonify({
                "status": "error", 
                "message": "❌ Tu usuario no tiene ninguna IP de etiquetadora Zebra asignada en el sistema."
            }), 400
            
        ip_zebra_dinamica = operador_data['etiquetadora']

        # 🔵 EXTRACCIÓN MAESTRA (Tu lógica se queda exactamente igual)
        cursor.callproc('sp_obtener_cajas_por_order', [order_id])
        cajas = safe_fetch_all(cursor)
        
        if not cajas:
            cursor.close()
            conn.close()
            return jsonify({"status": "error", "message": "❌ No hay contenedores registrados para este pedido."}), 404

        datos_para_pdf = []

        # 🔹 Recopilar info por caja
        for c in cajas:
            cursor.callproc('sp_obtener_info_packing_slip', [c['id']])
            info = safe_fetch_one(cursor)
            if not info:
                continue

            cursor.callproc('sp_obtener_registros_por_caja_pdf', [c['id']])
            registros = safe_fetch_all(cursor)
            
            datos_para_pdf.append({
                'info': info,
                'registros': registros
            })

        # 🔴 Cerrar conexión antes de procesar (Tal como lo tenías estructurado)
        cursor.close()
        conn.close()
        conn = None 
        cursor = None

        # --- PROCESAMIENTO DEL ZPL ---
        etiquetas_zpl = []
        fecha_generacion = datetime.now().strftime("%d/%m/%Y %H:%M:%S")

        for item in datos_para_pdf:
            info = item['info']
            registros = item['registros']
            
            total_piezas = sum(r['piezas'] for r in registros)
            nombre_empaque = str(info.get('nombre_caja', '')).lower()
        
            if info.get('es_pallet') == 1:
                tipo_contenedor = "Pallet"
            elif 'bolsa' in nombre_empaque:
                tipo_contenedor = "Bolsa"
            else:
                tipo_contenedor = "Caja"
            
            tipo_letra = "P" if info.get('es_pallet') == 1 else "C"
            total_cajas = info['total_cajas']
            numero_caja = info['numero_caja']

            # ✅ Código logístico correcto por caja
            codigo_logistico = f"{info['orden_surtido']}{str(numero_caja).zfill(2)}{tipo_letra}"

            zpl_externo = render_template(
                'pdf/etiqueta_zpl.txt',
                orden_surtido=info['orden_surtido'],
                numero_caja=numero_caja,
                tipo_contenedor=tipo_contenedor,
                cliente=info['cliente'],
                operador=info['nombre_operador'],
                direccion_envio=info['direccion_envio'],
                warehouse=info['warehouse'],
                grupo_almacen=info['grupo_almacen'],
                fecha_generacion=fecha_generacion,
                modo_libre=info['modo_libre'],
                total_cajas=total_cajas,
                total_piezas=total_piezas,
                registros=registros,
                codigo_logistico=codigo_logistico
            )

            zpl_externo = zpl_externo.encode('utf-8', 'replace').decode('utf-8')
            etiquetas_zpl.append(zpl_externo)

        zpl_final = '\n'.join(etiquetas_zpl)

        # =========================================================================
        # 🚀 ENVÍO DINÁMICO POR RED TCP/IP
        # =========================================================================
        puerto_zebra = 9100  # Puerto estándar raw de Zebra

        try:
            with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
                s.settimeout(5)  # 5 segundos de tolerancia
                s.connect((ip_zebra_dinamica, puerto_zebra))
                s.sendall(zpl_final.encode('utf-8', 'replace'))
            
            return jsonify({
                "status": "success", 
                "message": f"✅ Enviado con éxito a tu impresora asignada (IP: {ip_zebra_dinamica})."
            }), 200

        except Exception as e_red:
            print(f"🔥 Error de red con la Zebra del operador ({ip_zebra_dinamica}): {e_red}")
            return jsonify({
                "status": "error", 
                "message": f"❌ No se pudo conectar con la impresora (IP: {ip_zebra_dinamica}). ¿Está encendida y en la misma red?"
            }), 503

    except Exception as e:
        print(f"🔥 Error generando etiquetas múltiples ZPL: {e}")
        return jsonify({"status": "error", "message": str(e)}), 500

    finally:
        # Limpieza segura de conexiones sobrantes
        if cursor: 
            try:
                for _r in cursor.stored_results(): _r.fetchall()
            except: pass
        if cursor:
            try: cursor.close()
            except: pass
        if conn: 
            try: conn.close()
            except: pass
 
    
@operador_etiquetas.route('/api/reimprimir_etiquetas/interno/<int:order_id>', methods=['GET'])
@login_required
def reimprimir_etiquetas_interno(order_id):
    conn = None
    cursor = None
    
    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 🟢 1. OBTENER LA IP DE LA IMPRESORA DEL OPERADOR LOGUEADO
        operador_id = current_user.real_id

        datos_operador = sp_uno(cursor, 'sp_obtener_datos_operador', [operador_id])
        
        if not datos_operador or not datos_operador['impresora']:
            cursor.close()
            conn.close()
            return jsonify({
                "status": "error", 
                "message": "❌ Tu usuario no tiene una IP de impresora asignada."
            }), 400
            
        ip_impresora = datos_operador['impresora']

        # 🔵 2. EXTRACCIÓN MAESTRA
        cursor.callproc('sp_obtener_cajas_por_order', [order_id])
        cajas = safe_fetch_all(cursor)
        
        if not cajas:
            cursor.close()
            conn.close()
            return jsonify({
                "status": "error", 
                "message": "❌ No hay contenedores registrados para este pedido."
            }), 404

        # 🆕 Conteo de cajas hijas por padre, para TODO el pedido de una sola vez
        ids_cajas = [c['id'] for c in cajas]
        conteo_hijas = {}

        if ids_cajas:
            # La lista de ids viaja como arreglo JSON (ya no se arma un IN dinámico)
            for fila in sp_todos(cursor, 'sp_contar_cajas_hijas_lista', [json.dumps(ids_cajas)]):
                conteo_hijas[fila['parent_bulto_id']] = fila['total']

        datos_para_pdf = []

        for c in cajas:
            cursor.callproc('sp_obtener_info_packing_slip', [c['id']])
            info = safe_fetch_one(cursor)
            if not info:
                continue

            cursor.callproc('sp_obtener_registros_por_caja_pdf', [c['id']])
            registros = safe_fetch_all(cursor)

            total_hijas = conteo_hijas.get(c['id'], 0)  # 🆕 ya no se consulta aquí

            datos_para_pdf.append({
                'info': info,
                'registros': registros,
                'total_hijas': total_hijas
            })

        # 🔴 3. CERRAR CONEXIÓN ANTES DE PROCESAR PDF
        cursor.close()
        conn.close()
        conn = None 
        cursor = None

        # --- 4. PROCESAMIENTO DE HTML ---
        etiquetas_html = []
        fecha_generacion = datetime.now().strftime("%d/%m/%Y %H:%M:%S")

        ruta_logo = os.path.join(current_app.root_path, 'static', 'imagenes', 'letraLogo.png')
        logo_base64 = ""

        if os.path.exists(ruta_logo):
            with open(ruta_logo, "rb") as img_file:
                logo_base64 = base64.b64encode(img_file.read()).decode('utf-8')

        for item in datos_para_pdf:
            info = item['info']
            registros = item['registros']
            total_hijas = item['total_hijas']

            total_piezas = sum(r['piezas'] for r in registros)
            nombre_empaque = str(info.get('nombre_caja', '')).lower()

            if info.get('es_pallet') == 1:
                tipo_contenedor = "Pallet"
            elif 'bolsa' in nombre_empaque:
                tipo_contenedor = "Bolsa"
            else:
                tipo_contenedor = "Caja"

            tipo_letra = "P" if info.get('es_pallet') == 1 else "C"
            numero_formato = str(info['numero_caja']).zfill(2)
            codigo_logistico = f"{info['orden_surtido']}{numero_formato}{tipo_letra}"

            html_interno = render_template(
                'pdf/generadorPDF_caja_individual_dentro.html',
                orden_surtido=info['orden_surtido'],
                numero_caja=info['numero_caja'],
                tipo_contenedor=tipo_contenedor,
                cliente=info['cliente'],
                operador=info['nombre_operador'],
                direccion_envio=info['direccion_envio'],
                warehouse=info['warehouse'],
                grupo_almacen=info['grupo_almacen'],
                fecha_generacion=fecha_generacion,
                modo_libre=info['modo_libre'],
                total_cajas=info['total_cajas'],
                codigo_logistico=codigo_logistico,
                total_piezas=total_piezas,
                registros=registros,
                logo_base64=logo_base64,
                total_hijas=total_hijas
            )

            etiquetas_html.append(html_interno + '<div style="page-break-after: always;"></div>')

        # --- 5. GENERACIÓN DEL PDF ---
        html_content = '\n'.join(etiquetas_html)
        config = config_pdfkit()

        options = {
            'encoding': 'UTF-8',
            'enable-local-file-access': None,
            'page-size': 'Letter',
            'margin-top': '0.5in',
            'margin-right': '0.5in',
            'margin-bottom': '0.5in',
            'margin-left': '0.5in'
        }
    
        with semaforo_pdf:
            pdf_bytes = pdfkit.from_string(html_content, False, options=options, configuration=config)

        # --- 6. ENVÍO DIRECTO A LA IMPRESORA NORMAL DINÁMICA ---
        PORT = 9100

        try:
            with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
                s.settimeout(5.0)
                s.connect((ip_impresora, PORT))
                s.sendall(pdf_bytes)
            
            return jsonify({
                "status": "success", 
                "message": f"Etiquetas internas enviadas a la impresora {ip_impresora} para la orden {order_id}."
            }), 200

        except socket.timeout:
            return jsonify({
                "status": "error", 
                "message": f"La impresora {ip_impresora} no responde (Timeout)."
            }), 503
        except socket.error as e:
            return jsonify({
                "status": "error", 
                "message": f"Error de red con la impresora {ip_impresora}: {e}"
            }), 503

    except Exception as e:
        print(f"🔥 Error generando PDF masivo interno: {e}")
        return jsonify({"status": "error", "message": str(e)}), 500
        
    finally:
        if cursor: 
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except:
                pass
            
        if cursor:
            try:
                cursor.close()
            except:
                pass
            
        if conn: 
            try:
                conn.close()
            except:
                pass



@operador_etiquetas.route('/imprimir_pdf_orden/<int:orden_surtido>', methods=['GET'])
@login_required
def imprimir_pdf_orden(orden_surtido):

    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 🔹 Info principal
        info = sp_uno(cursor, 'sp_obtener_pedido_por_orden_surtido', [orden_surtido])

        # 🔹 Ciudad y Estado desde SP
        cursor.callproc('sp_Obtener_Estado_PorOrden', [orden_surtido])
        direccion_result = safe_fetch_one(cursor)

        cursor.close()
        conn.close()
        conn = None
        cursor = None

        if not info:
            return "❌ No existe la orden", 404

        # 🔹 Valores
        estado = direccion_result['estado'] if direccion_result else "N/A"
        ciudad = direccion_result['ciudad'] if direccion_result else "N/A"

        # -------------------------
        # LOGOS
        # -------------------------

        # 🔹 Logo de la empresa
        ruta_logo_empresa = os.path.join(
            current_app.root_path, 'static', 'imagenes', 'logo.png'
        )

        logo_empresa = ""
        if os.path.exists(ruta_logo_empresa):
            with open(ruta_logo_empresa, "rb") as f:
                logo_empresa = base64.b64encode(f.read()).decode('utf-8')

        # 🔹 Logo cliente (opcional): static/logos_clientes/<numero_cliente>.png|jpg
        base_path = os.path.join(
            current_app.root_path, 'static', 'logos_clientes'
        )

        logo_cliente = ""

        for ext in ['.png', '.jpg', '.jpeg']:
            ruta = os.path.join(base_path, f"{info['numero_cliente']}{ext}")
            if os.path.exists(ruta):
                with open(ruta, "rb") as f:
                    logo_cliente = base64.b64encode(f.read()).decode('utf-8')
                break

        # -------------------------
        # HTML
        # -------------------------

        html_content = render_template(
            'pdf/pdf_orden.html',
            cliente=info['cliente'],
            estado=estado,
            ciudad=ciudad,  
            orden_surtido=orden_surtido,
            logo_empresa=logo_empresa,
            logo_cliente=logo_cliente
        )

        # 🔥 GENERAR PDF
        pdf = HTML(string=html_content, base_url=request.host_url).write_pdf()

        response = make_response(pdf)
        response.headers['Content-Type'] = 'application/pdf'
        response.headers['Content-Disposition'] = f'inline; filename=Orden_{orden_surtido}.pdf'

        return response

    except Exception as e:
        print(f"🔥 Error: {e}")
        return str(e), 500

    finally:
        if cursor:
            try:
                for _r in cursor.stored_results():
                    _r.fetchall()
            except:
                pass

        if cursor:
            try:
                cursor.close()
            except:
                pass

        if conn:
            try:
                conn.close()
            except:
                pass

@operador_etiquetas.route('/api/generarPDF/operador/<orden_surtido>', methods=['GET', 'POST'])
@login_required
def generarPDF_Operador(orden_surtido):
    order_id = request.args.get('order_id')
    if not order_id:
        return "Falta order_id", 400

    # 1. Declarar vacías al inicio
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        config = config_pdfkit()

        # ---------------------------------------
        # Función interna para validar (usa el cursor)
        def fue_surtido_parcial(order_id, cursor):
            cursor.callproc('sp_fue_surtido_parcial', [order_id])
            for result in cursor.stored_results():
                row = result.fetchone()
                if row and row['resultado'] == 1:
                    return True
            return False

        # EXTRACCIÓN MAESTRA DE DATOS DE LA BD 
        
        # PEDIDO
        cursor.callproc('sp_buscar_pedido_orden_surtido_pdf', [orden_surtido])
        pedido = next(cursor.stored_results()).fetchone()
        
        if not pedido:
            return "Pedido no encontrado", 404

        # CONTENIDO
        cursor.callproc('sp_llamar_registros_pdf', [order_id])
        contenido = next(cursor.stored_results()).fetchall()

        # ADMIN APROBADOR
        cursor.callproc('sp_traer_nombre_admin_por_order', [order_id])
        admin_data = next(cursor.stored_results()).fetchone()

        # EVIDENCIAS
        cursor.callproc('sp_traer_evidencias_pdf', [order_id])
        evidencias_antes = next(cursor.stored_results()).fetchall()

        cursor.callproc('sp_traer_evidencias_pdf_despues', [order_id])
        evidencias_despues = next(cursor.stored_results()).fetchall()

        # VALIDAR PARCIALIDAD Y TRAER INCIDENCIAS
        parcial = fue_surtido_parcial(order_id, cursor)
        incidencias_orden = []
        incidencias_producto = []

        if parcial:
            cursor.callproc('sp_obtener_incidencias_parcial', (order_id,))
            results = list(cursor.stored_results())
            incidencias_orden = results[0].fetchall()
            incidencias_producto = results[1].fetchall()

        # 🚨 2. ¡EXTRAER Y SOLTAR! CERRAMOS LA CONEXIÓN YA MISMO 🚨
        # Ya sacamos toda la info de MySQL. Dejamos el Pool libre para los demás.
        try:
            for _r in cursor.stored_results():
                _r.fetchall()
        except: pass
        cursor.close()
        conn.close()
        cursor = None
        conn = None

        # PROCESAMIENTO PESADO DE CPU (Fuera de la BD) 
        
        evidencias_seleccionadas = evidencias_antes[:2] + evidencias_despues[:3]
        fotos = []
        for e in evidencias_seleccionadas:
            ruta = e['ruta_archivo']
            if os.path.exists(ruta):
                with open(ruta, "rb") as img:
                    fotos.append({
                        "base64": base64.b64encode(img.read()).decode()
                    })

        template_pdf = 'pdf/generadorPDF_parcial.html' if parcial else 'pdf/generadorPDF.html'

        # QR
        qr_url = url_publica(f"/operador_etiquetas/api/qr_completo/{orden_surtido}?order_id={order_id}")
        qr = qrcode.QRCode(version=1, error_correction=qrcode.constants.ERROR_CORRECT_H, box_size=10, border=4)
        qr.add_data(qr_url)
        qr.make(fit=True)

        img = qr.make_image(fill_color="black", back_color="white")
        buffer = BytesIO()
        img.save(buffer, format="PNG")
        qr_base64 = base64.b64encode(buffer.getvalue()).decode()

        options = {
            'encoding': 'UTF-8',
            'enable-local-file-access': None
        }

        # RENDERIZAR HTML
        html_logistica = render_template(
            template_pdf, orden_surtido=orden_surtido, pedido=pedido, contenido=contenido,
            admin_data=admin_data, qr_base64=qr_base64, fotos=[],
            incidencias_orden=incidencias_orden, incidencias_producto=incidencias_producto
        )

        html_cliente = render_template(
            template_pdf, orden_surtido=orden_surtido, pedido=pedido, contenido=contenido,
            admin_data=admin_data, qr_base64=qr_base64, fotos=fotos,
            incidencias_orden=[],incidencias_producto=[]
        )

        # 🚦 3. EL SEMÁFORO EN ACCIÓN (Limitando el CPU) 🚦
        # Envolvemos la creación de AMBOS PDFs en el semáforo
        with semaforo_pdf:
            pdf_logistica = pdfkit.from_string(html_logistica, False, options=options, configuration=config)
            pdf_cliente = pdfkit.from_string(html_cliente, False, options=options, configuration=config)

        # GUARDAR
        base = f"PDFs/ordenes/{order_id}"
        os.makedirs(base, exist_ok=True)

        with open(f"{base}/LOG-{orden_surtido}.pdf", "wb") as f:
            f.write(pdf_logistica)

        with open(f"{base}/CLI-{orden_surtido}.pdf", "wb") as f:
            f.write(pdf_cliente)

        response = make_response(pdf_cliente)
        response.headers['Content-Type'] = 'application/pdf'
        response.headers['Content-Disposition'] = f'inline; filename=CLI-{orden_surtido}.pdf'

        return response

    except Exception as e:
        return f"Error al generar PDF: {str(e)}", 500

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

# Ruta para obtener registros y evidencias vía QR
@operador_etiquetas.route('/api/qr_completo/<orden_surtido>', methods=['GET'])
@login_required
def qr_completo(orden_surtido):
    order_id = request.args.get('order_id')
    if not order_id:
        return jsonify({"error": "Falta order_id"}), 400

    # 1. Declarar vacías al inicio
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # Registros
        cursor.callproc('sp_llamar_registros_pdf', [order_id])
        registros = next(cursor.stored_results()).fetchall()

        # Evidencias
        cursor.callproc('sp_traer_evidencias_pdf', [order_id])
        evidencias = next(cursor.stored_results()).fetchall()

        # Separar por tipo
        antes_peso = []
        despues_peso = []

        for e in evidencias:
            if e['tipo'] == 'ANTES_PESO':
                antes_peso.append(e)
            elif e['tipo'] == 'DESPUES_PESO':
                despues_peso.append(e)

        # Reunir evidencias para mostrar en la plantilla
        evidencias_muestra = antes_peso + despues_peso

        return render_template(
            "pdf/qr_evidencias.html",
            orden_surtido=orden_surtido,
            order_id=order_id,
            registros=registros,
            evidencias=evidencias_muestra
        )

    except Exception as e:
        # En caso de error, mostramos el JSON con el problema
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



@operador_etiquetas.route('/api/imprimir_etiqueta_zebra/<int:id_pedido_caja>', methods=['GET'])
@login_required
def imprimir_etiqueta_zebra_individual(id_pedido_caja):
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        # 1. ¿Esta unidad (el pallet que se acaba de cerrar) TIENE hijas?
        hijas = sp_todos(cursor, 'sp_listar_cajas_hijas', [id_pedido_caja])

        if not hijas:
            # No es un pallet con sub-cajas (es una caja normal, o un pallet sin hijas)
            cursor.close()
            conn.close()
            return jsonify({
                "status": "skip",
                "message": "Esta unidad no tiene sub-cajas; no aplica impresión Zebra aquí."
            }), 200

        # IP de la Zebra asignada al operador actual
        operador_id = current_user.real_id
        operador_data = sp_uno(cursor, 'sp_obtener_datos_operador', [operador_id])

        if not operador_data or not operador_data.get('etiquetadora'):
            cursor.close()
            conn.close()
            return jsonify({
                "status": "error",
                "message": "❌ Tu usuario no tiene ninguna IP de etiquetadora Zebra asignada en el sistema."
            }), 400

        ip_zebra_dinamica = operador_data['etiquetadora']

        # 2. Construir el ZPL de cada hija y concatenarlas en un solo envío
        fecha_generacion = datetime.now().strftime("%d/%m/%Y %H:%M:%S")
        etiquetas_zpl = []

        for hija in hijas:
            cursor.callproc('sp_obtener_info_packing_slip', [hija['id']])
            info = safe_fetch_one(cursor)
            if not info:
                continue

            cursor.callproc('sp_obtener_registros_por_caja_pdf', [hija['id']])
            registros = safe_fetch_all(cursor)

            total_piezas = sum(r['piezas'] for r in registros)
            nombre_empaque = str(info.get('nombre_caja', '')).lower()

            if info.get('es_pallet') == 1:
                tipo_contenedor = "Pallet"
            elif 'bolsa' in nombre_empaque:
                tipo_contenedor = "Bolsa"
            else:
                tipo_contenedor = "Caja"

            tipo_letra = "P" if info.get('es_pallet') == 1 else "C"
            total_cajas = info['total_cajas']
            numero_caja = info['numero_caja']

            codigo_logistico = f"{info['orden_surtido']}{str(numero_caja).zfill(2)}{tipo_letra}"

            zpl_hija = render_template(
                'pdf/etiqueta_zpl.txt',
                orden_surtido=info['orden_surtido'],
                numero_caja=numero_caja,
                tipo_contenedor=tipo_contenedor,
                cliente=info['cliente'],
                operador=info['nombre_operador'],
                direccion_envio=info['direccion_envio'],
                warehouse=info['warehouse'],
                grupo_almacen=info['grupo_almacen'],
                fecha_generacion=fecha_generacion,
                modo_libre=info['modo_libre'],
                total_cajas=total_cajas,
                total_piezas=total_piezas,
                registros=registros,
                codigo_logistico=codigo_logistico
            )
            etiquetas_zpl.append(zpl_hija.encode('utf-8', 'replace').decode('utf-8'))

        cursor.close()
        conn.close()
        conn = None
        cursor = None

        if not etiquetas_zpl:
            return jsonify({"status": "skip", "message": "No se generó contenido ZPL para las hijas de este pallet."}), 200

        zpl_final = '\n'.join(etiquetas_zpl)

        # 3. Envío único por red a la Zebra, con TODAS las etiquetas de las hijas juntas
        puerto_zebra = 9100

        try:
            with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
                s.settimeout(5)
                s.connect((ip_zebra_dinamica, puerto_zebra))
                s.sendall(zpl_final.encode('utf-8', 'replace'))

            return jsonify({
                "status": "success",
                "message": f"✅ {len(etiquetas_zpl)} etiqueta(s) de sub-cajas enviadas a tu impresora (IP: {ip_zebra_dinamica})."
            }), 200

        except Exception as e_red:
            print(f"🔥 Error de red con la Zebra del operador ({ip_zebra_dinamica}): {e_red}")
            return jsonify({
                "status": "error",
                "message": f"❌ No se pudo conectar con la impresora (IP: {ip_zebra_dinamica})."
            }), 503

    except Exception as e:
        print(f"🔥 Error generando etiquetas de sub-cajas ZPL: {e}")
        return jsonify({"status": "error", "message": str(e)}), 500
    finally:
        if cursor:
            try: cursor.close()
            except: pass
        if conn:
            try: conn.close()
            except: pass