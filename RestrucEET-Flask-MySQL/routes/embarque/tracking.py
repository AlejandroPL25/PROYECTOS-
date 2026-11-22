import os
import re
import mysql
import requests
import urllib3
from flask import Blueprint, jsonify, render_template
from dotenv import load_dotenv

from db.db import conectar_db, sp_uno, sp_todos

urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)
load_dotenv()

tracking = Blueprint('tracking', __name__, url_prefix='/api/tracking')


# Creamos el diccionario de homologación global 
STATUS_MAPPING = {
    "almex": {
        "38":  "en_bodega",
        "54":  "en_bodega",
        "8":   "en_bodega",
        "2":   "en_bodega",
        "6":   "en_camino",
        "7":   "en_camino",
        "138": "en_camino",
        "3":   "en_camino",
        "53":  "en_camino",
        "4":   "entregado"
    },
    "local": {
        "0": "en_bodega",  
        "1": "en_bodega", 
        "2": "en_bodega", 
        "3": "en_bodega",
        "4": "en_bodega", 
        "5": "en_camino",
        "6": "entregado",
        # 8 = 'Surtiendo'. Va al final del ENUM para no recorrer los ordinales
        # anteriores; homologa a en_bodega igual que el resto de estados previos
        # al envío. El stepper granular no usa este índice, usa statusDetalle.
        "8": "en_bodega"
    },
    "estafeta": {
        "01":  "en_bodega",   "002": "en_bodega",
        "02":  "en_camino",   "03":  "en_camino",   "04":  "en_camino",   "05":  "en_camino",
        "001": "en_camino",   "003": "en_camino",   "004": "en_camino",   "005": "en_camino",
        "017": "en_camino",   "024": "en_camino",   "050": "en_camino",   "051": "en_camino",
        "052": "en_camino",   "053": "en_camino",   "054": "en_camino",   "065": "en_camino",
        "069": "en_camino",   "071": "en_camino",   "073": "en_camino",   "078": "en_camino",
        "080": "en_camino",   "081": "en_camino",   "082": "en_camino",   "111": "en_camino",
        "06":  "entregado",   "07":  "entregado",
        "006": "incidencia",  "007": "incidencia",  "008": "incidencia",  "009": "incidencia",
        "010": "incidencia",  "011": "incidencia",  "012": "incidencia",  "013": "incidencia",
        "014": "incidencia",  "015": "incidencia",  "016": "incidencia",  "018": "incidencia",
        "019": "incidencia",  "020": "incidencia",  "021": "incidencia",  "022": "incidencia",
        "025": "incidencia",  "026": "incidencia",  "027": "incidencia",  "031": "incidencia",
        "032": "incidencia",  "033": "incidencia",  "036": "incidencia",  "037": "incidencia",
        "038": "incidencia",  "039": "incidencia",  "040": "incidencia",  "041": "incidencia",
        "043": "incidencia",  "044": "incidencia",  "045": "incidencia",  "046": "incidencia",
        "047": "incidencia",  "055": "incidencia",  "056": "incidencia",  "058": "incidencia",
        "063": "incidencia",  "064": "incidencia",  "072": "incidencia",  "074": "incidencia",
        "076": "incidencia",  "077": "incidencia",  "079": "incidencia",  "091": "incidencia",
        "092": "incidencia",  "093": "incidencia",  "094": "incidencia",  "097": "incidencia",
        "098": "incidencia",  "099": "incidencia",  "100": "incidencia",  "101": "incidencia",
        "102": "incidencia",  "103": "incidencia",  "104": "incidencia",  "110": "incidencia",
        "115": "incidencia",  "116": "incidencia",  "118": "incidencia",  "119": "incidencia",
        "120": "incidencia",  "121": "incidencia",  "123": "incidencia",  "124": "incidencia",
        "125": "incidencia",  "126": "incidencia",  "129": "incidencia",
        "029": "cancelado",   "048": "cancelado",   "049": "cancelado",   "060": "cancelado",
        "061": "cancelado",   "062": "cancelado",   "066": "cancelado",   "075": "cancelado",
        "105": "cancelado"
    }
}

# ==========================================
# --- FUNCIONES DE ALMEX ---
# ==========================================
def obtener_token_almex():
    api_key = os.getenv("ALMEX_SUBSCRIPTION_KEY")
    url_auth = f"https://api.almex.com.mx/auth/token?subscription-key={api_key}"
    payload = {
        "userName": os.getenv("ALMEX_USER"),
        "password": os.getenv("ALMEX_PASSWORD"),
        "numberAccount": os.getenv("ALMEX_ACCOUNT"),
        "project": 0
    }
    response = requests.post(url_auth, json=payload, headers={"Content-Type": "application/json"}, timeout=10, verify=False)
    return response.json().get("response", {}).get("token") if response.status_code == 200 else None

def obtener_tracking_almex(guia, token):
    # Almex no distingue endpoint por tipo de identificador: el mismo
    # endpoint acepta tanto la guía como el código de rastreo, ya que
    # ambos se guardan en la misma columna (envios_guias.guia) y se
    # pasan tal cual llegan.
    api_key = os.getenv("ALMEX_SUBSCRIPTION_KEY")
    url_tracking = f"https://api.almex.com.mx/tracking/{guia}/events?subscription-key={api_key}"
    headers = {"Authorization": f"Bearer {token}", "Accept": "application/json"}
    response = requests.get(url_tracking, headers=headers, timeout=10, verify=False)
    return response.json() if response.status_code == 200 else {}

def mapear_almex(data, guia_input):
    eventos = data.get("response", [])
    tracking_num = guia_input
    info_evento = {
        "descriptionEvent": "Sin registros",
        "dateLastEvent": "N/A"
    }
    
    if eventos:
        e = eventos[0] # Almex suele traer el más reciente al inicio
        tracking_num = e.get("trackingNumber", e.get("TrackingNumber", guia_input))
        
        # Extraemos el código numérico del evento (ej. 4)
        codigo_evento = str(e.get("trackingIdEvent", ""))
        
        # Homologamos el estatus usando nuestro diccionario
        estatus_homologado = STATUS_MAPPING["almex"].get(codigo_evento, "desconocido")
        
        info_evento = {
            "descriptionEvent": estatus_homologado,
            "dateLastEvent": e.get("dateLastEvent", "Fecha no disponible")
        }
    
    return tracking_num, info_evento

# ==========================================
# --- FUNCIONES DE ESTAFETA ---
# ==========================================
def obtener_token_estafeta():
    url_token = os.getenv("ESTAFETA_URL_TOKEN")
    payload = {
        "grant_type": "client_credentials",
        "client_id": os.getenv("ESTAFETA_CLIENT_ID"),
        "client_secret": os.getenv("ESTAFETA_CLIENT_SECRET"),
        "scope": os.getenv("ESTAFETA_SCOPE")
    }
    headers = {"Content-Type": "application/x-www-form-urlencoded"}
    try:
        response = requests.post(url_token, data=payload, headers=headers, timeout=10, verify=False)
        return response.json().get("access_token") if response.status_code == 200 else None
    except requests.exceptions.RequestException:
        return None


# searchType de Estafeta confirmado: 0 = guía (waybill), 1 = código de rastreo.
# Se dejan como variable de entorno por si Estafeta los llegara a cambiar,
# pero el default ya es el valor correcto.
ESTAFETA_SEARCHTYPE_GUIA = int(os.getenv("ESTAFETA_SEARCHTYPE_GUIA", "0"))
ESTAFETA_SEARCHTYPE_RASTREO = int(os.getenv("ESTAFETA_SEARCHTYPE_RASTREO", "1"))


def _consultar_estafeta(guia, token, search_type):
    url_tracking = os.getenv("ESTAFETA_URL_TRACKING")
    api_key_pro = os.getenv("ESTAFETA_API_KEY_PRO")
    headers = {
        "Content-Type": "application/json",
        "Authorization": f"Bearer {token}",
        "apikey": api_key_pro
    }
    payload = {
        "inputType": 0,
        "itemsSearch": [guia],
        "searchType": search_type
    }
    try:
        response = requests.post(url_tracking, json=payload, headers=headers, timeout=10, verify=False)
        return response.json() if response.status_code == 200 else {}
    except requests.exceptions.RequestException:
        return {}


def _tiene_eventos_validos(data):
    """
    Un itemHistories no vacío NO implica que haya resultado válido: Estafeta
    puede regresar un item con 'error' (ej. longitud de guía inválida) y
    'histories' vacío cuando se buscó con el searchType incorrecto
    (guía vs código de rastreo). Aquí validamos que el primer item no
    traiga error y que además tenga al menos un evento en 'histories'.
    """
    item_histories = data.get("itemHistories", [])
    if not item_histories:
        return False

    item = item_histories[0]
    if item.get("error"):
        return False

    return bool(item.get("histories"))


def obtener_tracking_estafeta(guia, token):
    """
    Intenta primero como guía (searchType=0). Si no regresa eventos válidos
    (o Estafeta responde con error, p. ej. longitud de guía inválida porque
    en realidad es un código de rastreo), reintenta automáticamente con
    searchType=1.
    """
    data = _consultar_estafeta(guia, token, ESTAFETA_SEARCHTYPE_GUIA)
    if _tiene_eventos_validos(data):
        return data

    if ESTAFETA_SEARCHTYPE_RASTREO != ESTAFETA_SEARCHTYPE_GUIA:
        data_rastreo = _consultar_estafeta(guia, token, ESTAFETA_SEARCHTYPE_RASTREO)
        if _tiene_eventos_validos(data_rastreo):
            return data_rastreo

    return data  # regresa la última respuesta (probablemente vacía/con error) para no perder el mensaje de error original

def mapear_estafeta(data, guia_input):
    item_histories = data.get("itemHistories", [])
    tracking_num = guia_input
    info_evento = {
        "descriptionEvent": "Sin registros",
        "dateLastEvent": "N/A"
    }
    
    if item_histories:
        item = item_histories[0]
        informacion = item.get("information", {})
        tracking_num = informacion.get("trackingCode", informacion.get("waybillCode", guia_input))
        
        historiales = item.get("histories", [])
        if historiales:
            # Estafeta ordena de más viejo a más nuevo. Tomamos el ÚLTIMO [-1]
            ultimo_evento = historiales[-1]
            
            # Extraemos el código de estafeta (ej. "01", "06")
            codigo_evento = str(ultimo_evento.get("code", "")).strip()
            
            # Homologamos el estatus usando nuestro diccionario
            estatus_homologado = STATUS_MAPPING["estafeta"].get(codigo_evento, "desconocido")
            
            info_evento = {
                "descriptionEvent": estatus_homologado,
                "dateLastEvent": ultimo_evento.get("eventDateTime", "Fecha no disponible")
            }
            
    return tracking_num, info_evento
# ==========================================
# --- DESTINO Y FECHA DEL ÚLTIMO MOVIMIENTO ---
# ==========================================

# Columna de orders que sella cada estado del stepper, en orden de preferencia
# (la primera que no venga NULL es la que se muestra). Las llaves son el texto
# crudo del ENUM de orders.status, no el estatus homologado.
#
# Se sigue el mismo criterio que _obtener_tiempos() del panel de vendedores
# (routes/vendedores/tracking.py): 'Pendiente' = surtido, y su hora real es
# surtido_at cuando el worker lo promovió desde 'Surtiendo'; si es NULL (pedidos
# que bajaron ya surtidos) se cae a created_at.
COLUMNA_FECHA_POR_STATUS = {
    "surtiendo":       ("created_at", "fecha_pedido"),
    "pendiente":       ("surtido_at", "created_at"),
    "en curso":        ("started_at", "surtido_at", "created_at"),
    "surtido":         ("finished_at", "started_at"),
    "surtido parcial": ("finished_at", "started_at"),
    "enviado":         ("enviado_at", "finished_at"),
    "entregado":       ("fecha_entrega", "enviado_at"),
    "cancelado":       ("finished_at", "created_at"),
}


def _formatear_fecha(valor):
    """Mismo formato que usa el panel de vendedores: dd/mm/aaaa hh:mm."""
    try:
        return valor.strftime('%d/%m/%Y %H:%M') if valor else None
    except AttributeError:
        return str(valor) if valor else None


def _fecha_ultimo_movimiento(fila):
    """Fecha en que se selló el estado actual del pedido, según su status."""
    clave = str(fila.get('status') or '').strip().lower()
    for columna in COLUMNA_FECHA_POR_STATUS.get(clave, ()):
        valor = fila.get(columna)
        if valor:
            return _formatear_fecha(valor)
    return None


def extraer_destino(direccion):
    """Saca 'Ciudad, Estado' de orders.direccion_envio.

    El worker arma la dirección como
    'Calle Num, Colonia, Poblacion, Estado, C.P. 12345' (ver worker.py), así
    que la ciudad es la penúltima parte antes del estado. Se ancla en el
    fragmento que trae el CP; si esa dirección no lo trae, se asume que las
    dos últimas partes son Ciudad y Estado.
    """
    if not direccion:
        return None

    # No se descartan los fragmentos vacíos: la posición es la que identifica
    # cada campo. Cuando el ERP no tiene Poblacion, la dirección llega como
    # '..., Colonia, , Estado, C.P. 12345' y colapsar los vacíos recorrería
    # todo, haciendo pasar la colonia -o hasta la calle- por ciudad.
    partes = [p.strip() for p in str(direccion).split(',')]
    if len(partes) < 2:
        return None

    # Se busca de derecha a izquierda y priorizando el prefijo 'C.P.' porque un
    # número exterior de 5 dígitos al inicio de la calle también matchea \d{5}.
    indice_cp = next(
        (i for i in reversed(range(len(partes))) if 'c.p' in partes[i].lower()),
        None
    )
    if indice_cp is None:
        indice_cp = next(
            (i for i in reversed(range(len(partes))) if re.search(r'\b\d{5}\b', partes[i])),
            len(partes)
        )

    ciudad = partes[indice_cp - 2] if indice_cp >= 2 else None
    estado = partes[indice_cp - 1] if indice_cp >= 1 else None

    destino = ', '.join(p for p in (ciudad, estado) if p)
    return destino or None


def obtener_destino_orden(orden_surtido):
    """Destino de una orden a partir de su dirección de envío registrada."""
    if not orden_surtido:
        return None

    conn = None
    cursor = None

    try:
        conn = conectar_db()
        if conn is None:
            return None

        cursor = conn.cursor(dictionary=True)
        fila = sp_uno(cursor, 'sp_obtener_pedido_por_orden_surtido', [str(orden_surtido)])
        return extraer_destino(fila.get('direccion_envio')) if fila else None

    except mysql.connector.Error as error:
        print(f"Error al consultar el destino de la orden: {error}")
        return None
    finally:
        if cursor is not None:
            cursor.close()
        if conn is not None and conn.is_connected():
            conn.close()


def existe_orden_local(orden_surtido):
    conn = None
    cursor = None

    try:
        conn = conectar_db()
        cursor = conn.cursor(dictionary=True)

        return sp_uno(cursor, 'sp_obtener_pedido_por_orden_surtido', [str(orden_surtido)]) is not None

    except mysql.connector.Error as error:
        print(error)
        return False

    finally:
        if cursor:
            cursor.close()
        if conn and conn.is_connected():
            conn.close()

# ==========================================
# --- ENRUTAMIENTO INTELIGENTE ---
# ==========================================
def identificar_proveedor(guia):
    # No requiere cambios: guía y código de rastreo se guardan en la misma
    # columna envios_guias.guia, así que este JOIN ya matchea cualquiera
    # de los dos valores tal cual llegan por parámetro.
    guia_limpia = str(guia).strip()
    
    conn = None
    cursor = None
    paqueteria = None
    orden_surtido = None
    
    try:
        conn = conectar_db()
        if conn is None:
            print("No se pudo establecer conexión a la base de datos.")
            return None, None

        cursor = conn.cursor(dictionary=True)
        resultado = sp_uno(cursor, 'sp_identificar_proveedor_guia', [guia_limpia])
        
        
        if resultado:
            if resultado['paqueteria'] is not None:
                paqueteria = str(resultado['paqueteria']).lower().strip()
            orden_surtido = resultado['orden_surtido']
            
    except mysql.connector.Error as error:
        print(f"Error al consultar MySQL: {error}")
    finally:
        if cursor is not None:
            cursor.close()
        if conn is not None and conn.is_connected():
            conn.close()

    return paqueteria, orden_surtido


def obtener_status_local(orden_surtido):
    conn = None
    cursor = None
    info_evento = {
        "descriptionEvent": "Sin registros",
        "statusDetalle": "desconocido",
        "dateLastEvent": "N/A",
        "fechaUltimoMovimiento": None,
        "destino": None
    }

    try:
        conn = conectar_db()
        if conn is None:
            print("No se pudo establecer conexión a la base de datos.")
            return info_evento

        cursor = conn.cursor(dictionary=True)
        # El SP genérico regresa el pedido completo + status_index (posición del ENUM)
        resultado = sp_uno(cursor, 'sp_obtener_pedido_por_orden_surtido', [str(orden_surtido)])
        
        if resultado:
            # Homologado: se mantiene igual que antes, para no romper otras
            # partes del sistema que ya consumen este campo (en_bodega,
            # en_camino, entregado).
            status_idx = str(int(resultado.get('status_index')))
            estatus_homologado = STATUS_MAPPING["local"].get(status_idx, "desconocido")

            # Detalle crudo: texto real del ENUM (Surtiendo, Pendiente,
            # En curso, Surtido, Empacado, En camino, Entregado, Cancelado).
            # Este es el que usa el stepper granular del cliente.
            status_detalle = str(resultado.get('status') or "").strip()

            fecha = resultado.get('finished_at') or resultado.get('fecha_entrega') or resultado.get('fecha_pedido')

            info_evento = {
                "descriptionEvent": estatus_homologado,
                "statusDetalle": status_detalle if status_detalle else "desconocido",
                "dateLastEvent": str(fecha) if fecha else "Fecha no disponible",
                # Hora en que se selló el estado actual (la que pinta el
                # "Último movimiento" del stepper), no la fecha promesa.
                "fechaUltimoMovimiento": _fecha_ultimo_movimiento(resultado),
                "destino": extraer_destino(resultado.get('direccion_envio'))
            }
            
    except mysql.connector.Error as error:
        print(f"Error al consultar MySQL (orders): {error}")
    finally:
        if cursor is not None:
            cursor.close()
        if conn is not None and conn.is_connected():
            conn.close()
    return info_evento
# ==========================================
# --- RUTA PRINCIPAL ---
# ==========================================
@tracking.route('/<numero_guia>', methods=['GET'])
def get_tracking(numero_guia):
    proveedor, orden_surtido = identificar_proveedor(numero_guia)


    if not proveedor:
        # Sin fila en envios (o con paqueteria NULL): el pedido todavía está en
        # piso -Surtiendo / Surtido / Empacando / Empacado- y NADIE le ha
        # asignado paquetería. Se seguía respondiendo "local", y el front lo
        # pintaba como "Entrega local" aunque nunca se hubiera decidido el
        # medio de envío. paqueteria_asignada=False le dice al front que
        # oculte el badge en lugar de inventar una paquetería.
        orden_local = orden_surtido or numero_guia
        if existe_orden_local(orden_local):
            datos_mapeados = obtener_status_local(orden_local)
            return jsonify({
                "success": True,
                "proveedor": "local",
                "paqueteria_asignada": False,
                "destino": datos_mapeados.get("destino"),
                "TrackingNumber": orden_local,
                "data": datos_mapeados
            })

        return jsonify({
            "success": False,
            "message": f"La orden o guía {numero_guia} no se encuentra registrada en el sistema."
        }), 404

    tracking_id = numero_guia
    datos_mapeados = {}

    # --- FLUJO ESTAFETA ---
    if proveedor == "estafeta":
        token = obtener_token_estafeta()
        
        if not token:
            return jsonify({
                "success": False,
                "message": "Error de autenticación con Estafeta"
            }), 401

        # obtener_tracking_estafeta ya intenta guía y código de rastreo
        # internamente (ver ESTAFETA_SEARCHTYPE_GUIA / _RASTREO), validando
        # con _tiene_eventos_validos que la respuesta no venga marcada
        # como error (p. ej. longitud de guía inválida).
        raw_data = obtener_tracking_estafeta(numero_guia, token)

        if not _tiene_eventos_validos(raw_data):
            return jsonify({
                "success": False,
                "message": "Guía o código de rastreo de Estafeta no encontrado o sin eventos"
            }), 404

        tracking_id, datos_mapeados = mapear_estafeta(raw_data, numero_guia)
        

    # --- FLUJO ALMEX ---
    elif proveedor == "almex":
        token = obtener_token_almex()
       

        if not token:
            return jsonify({
                "success": False,
                "message": "Error de autenticación con Almex"
            }), 401

        # Almex usa el mismo endpoint para guía o código de rastreo,
        # el valor se pasa tal cual.
        raw_data = obtener_tracking_almex(numero_guia, token)
        

        if not raw_data:
            return jsonify({
                "success": False,
                "message": "Guía o código de rastreo de Almex no encontrado o sin eventos"
            }), 404

        tracking_id, datos_mapeados = mapear_almex(raw_data, numero_guia)
        

    # --- FLUJO LOCAL ---
    elif proveedor == "local":
        orden = orden_surtido if orden_surtido else numero_guia
        datos_mapeados = obtener_status_local(orden)
       

    # El destino sale siempre de la dirección de envío registrada en orders:
    # ni Almex ni Estafeta regresan officeLocation en estos endpoints, que era
    # lo único que el front intentaba leer.
    destino = datos_mapeados.get("destino") if isinstance(datos_mapeados, dict) else None
    if not destino:
        destino = obtener_destino_orden(orden_surtido or numero_guia)

    return jsonify({
        "success": True,
        "proveedor": proveedor,
        "paqueteria_asignada": True,
        "destino": destino,
        "TrackingNumber": tracking_id,
        "data": datos_mapeados
    })

# ==========================================
# --- BÚSQUEDA POR ORDEN / FACTURA (LISTA DE GUÍAS) ---
# ==========================================
@tracking.route('/buscar/<termino>', methods=['GET'])
def buscar_guias(termino):
    """
    Busca por orden_surtido, factura o guia directamente. Si el término
    tiene UNA sola guía asociada, regresa el tracking completo de una vez
    (sin obligar al usuario a un clic extra). Si tiene VARIAS, regresa
    la lista para que el usuario elija cuál rastrear. Si no encuentra
    nada en envios_guias (ej. envío local sin guía, o guía aún no
    descargada del ERP), cae de vuelta a la lógica original de
    get_tracking(), que ya contempla esos casos.
    """
    termino_limpio = str(termino).strip()

    conn = None
    cursor = None
    filas = []

    try:
        conn = conectar_db()
        if conn is None:
            return jsonify({
                "success": False,
                "message": "No se pudo establecer conexión a la base de datos."
            }), 500

        cursor = conn.cursor(dictionary=True)
        filas = sp_todos(cursor, 'sp_buscar_guias_termino', [termino_limpio])

    except mysql.connector.Error as error:
        print(f"Error al buscar guías: {error}", flush=True)
        return jsonify({
            "success": False,
            "message": "Error consultando la base de datos."
        }), 500
    finally:
        if cursor is not None:
            cursor.close()
        if conn is not None and conn.is_connected():
            conn.close()

    if filas:
        # Una sola guía asociada: no tiene caso mostrar una lista de 1
        # elemento, hacemos el tracking directo.
        if len(filas) == 1:
            return get_tracking(filas[0]['guia'])

        # Varias guías: regresamos la lista para que el usuario elija.
        guias = [
            {
                "guia": f["guia"],
                "factura": f["factura"],
                "paqueteria": (f["paqueteria"] or "").lower().strip()
            }
            for f in filas
        ]
        return jsonify({
            "success": True,
            "multiple": True,
            "orden_surtido": filas[0]["orden_surtido"],
            "guias": guias
        })

    # No hay guías asociadas todavía: puede ser envío local (sin guía) o
    # el término no exista. Reutilizamos get_tracking(), que ya maneja
    # ambos casos (local vía existe_orden_local, o 404 si no existe).
    return get_tracking(termino_limpio)

@tracking.route('/rastreo')
def mostrar_rastreo():
    # Flask buscará este archivo dentro de la carpeta 'templates'
    return render_template('embarque/tracking_pedido.html')