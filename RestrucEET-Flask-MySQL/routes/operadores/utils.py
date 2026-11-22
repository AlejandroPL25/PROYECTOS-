import os

from flask import current_app, request
from flask.cli import load_dotenv
from db.db import conectar_db, sp_uno, sp_todos
import re

import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart

load_dotenv()

def numeros_clientes_express():
    """Números de cliente que siempre siguen el flujo express (e-commerce).
    Se configuran en el .env (CLIENTES_EXPRESS=1001,1002,...) para no dejar
    identificadores reales de clientes dentro del código."""
    return {
        c.strip().lstrip('0')
        for c in os.getenv('CLIENTES_EXPRESS', '').split(',')
        if c.strip()
    }


"""
Descripcion: Esta función calcula el puntaje final de un participante en una competencia. 
El puntaje se determina sumando los puntos obtenidos en cada etapa de la competencia, 
aplicando ciertos factores de ponderación y descuentos según las reglas establecidas. 
El resultado final se devuelve como un valor numérico que representa el puntaje total del participante.
"""

def calcularPuntajeFinal(id_order, operador_id): 
    # Conectar a la base de datos
    conn = conectar_db()
    cursor = conn.cursor(buffered=True)
    
    puntaje_total = 0

    try:
        # OBTENER LA LISTA DE PRODUCTOS DE LA ORDEN
        products = sp_todos(cursor, 'sp_listar_content_pedido', [id_order])
        
        variedad = len(products) 
        
        # Asignación del factor según la variedad de productos
        if variedad == 1:
            factor = 1
        elif variedad >= 2 and variedad <= 3:
            factor = 1.1
        elif variedad >= 4 and variedad <= 6:
            factor = 1.3
        elif variedad >= 7 and variedad <= 19:
            factor = 1.5
        else:
            factor = 2

        # Calcular el puntaje sumando los productos
        for product in products:
            product_sku = product[0]
            cantidad = product[1]
            
            resultado = sp_uno(cursor, 'sp_obtener_puntaje_por_sku', [product_sku])

            if resultado:
                puntaje_total += resultado[0] * cantidad
            else:
                current_app.logger.warning(f"Producto con sku {product_sku} no encontrado en la tabla de puntajes.")

        # Aplicar factor y convertir a entero
        puntaje_total *= factor
        puntaje_total = int(puntaje_total) 
        
        # Logs formateados correctamente con f-strings para evitar errores en Flask
        current_app.logger.warning(f"Tipo de puntaje: {type(puntaje_total)}, Valor: {puntaje_total}")
        current_app.logger.warning(f"DEBUG products: {products}")
        current_app.logger.warning(f"DEBUG operador_id: {operador_id}")

        current_app.logger.info(f"Actualizando puntaje del operador con id {operador_id} sumando {puntaje_total} puntos.")
        
        # SOLUCIÓN AL NULL: COALESCE(puntaje_total, 0) toma el valor actual o un 0 si es NULL antes de sumar
        filas_afectadas = sp_uno(cursor, 'sp_sumar_puntaje_operador', [operador_id, puntaje_total])[0]
        conn.commit()

        # Validación extra por si el operador_id no existe en la base de datos
        if filas_afectadas == 0:
            current_app.logger.error(f"Error: No se encontró ningún operador con el ID {operador_id}. Ninguna fila fue actualizada.")
        else:
            current_app.logger.info(f"Puntaje actualizado con éxito. Filas afectadas: {filas_afectadas}")

    except Exception as e:
        current_app.logger.error(f"Error crítico al calcular o actualizar el puntaje del operador: {e}")
        # En caso de error, puedes decidir si retornar 0 o propagar la excepción
        puntaje_total = 0 
        
    finally:
        # El bloque finally garantiza que la base de datos se cierre pase lo que pase
        cursor.close()
        conn.close()

    return puntaje_total


def extraer_numero_serie(token):
    """
    Extrae SOLO la parte numérica final de un código escaneado, ignorando
    cualquier letra que traiga pegada (prefijos de ubicación, marca, etc.
    que a veces vienen dentro del QR pero que NO son parte del número de
    serie real). Conserva los ceros a la izquierda tal como vienen.
    Devuelve None si el token no contiene ningún dígito (código inválido).
    """
    match = re.search(r"(\d+)$", token.strip())
    if match:
        return match.group(1)
    return None


def expandir_rango_series(inicio, fin):
    """
    Expande un rango de series. Las series que se guardan en la base de
    datos son SIEMPRE números puros: si el QR trae letras pegadas a los
    números (prefijos, etc.), se ignoran y solo se conserva la parte
    numérica de cada extremo del rango.
    """
    num_inicio_str = extraer_numero_serie(inicio)
    num_fin_str = extraer_numero_serie(fin)

    if num_inicio_str is None or num_fin_str is None:
        # No se pudo extraer un número de alguno de los extremos: no hay
        # forma segura de expandir el rango, así que no se expande.
        return []

    num_inicio = int(num_inicio_str)
    num_fin = int(num_fin_str)
    ancho_numero = len(num_inicio_str)  # conserva los ceros a la izquierda

    if num_fin < num_inicio or (num_fin - num_inicio) > 1000:
        return [num_inicio_str, num_fin_str]

    return [str(i).zfill(ancho_numero) for i in range(num_inicio, num_fin + 1)]


def parsear_qr_desde_mysql(qr_texto, cursor=None):
    """
    Convierte el texto crudo escaneado (desde computadora o handheld) en una
    lista de códigos de serie individuales, expandiendo rangos tipo
    "INICIO TO FIN" (o separados por '-', "'" o ',').

    Las series que se guardan SIEMPRE son números puros: aunque el QR traiga
    letras (prefijos de ubicación, marca, etc.), esas letras se descartan y
    solo se conserva la parte numérica de cada código. Esto también permite
    detectar "TO" de forma simple y segura sin importar si viene pegado a
    los números (típico de la handheld, que a veces no deja espacio o corta
    la línea justo después del TO): como ningún código real es puramente
    "TO", cualquier aparición de esas letras es, sin ambigüedad, un
    separador de rango.
    """
    series_totales = []

    # 1. LIMPIEZA TOTAL: convertimos todo a una sola línea plana, eliminando
    # cualquier salto de línea/tab (el problema típico de la handheld)
    texto_plano = " ".join(qr_texto.upper().replace('\r', ' ').replace('\n', ' ').replace('\t', ' ').split())

    # 2. Normalizamos todos los separadores posibles (TO, -, ', ,) a " TO "
    #
    # Aunque el resultado final siempre es numérico, "TO" solo cuenta como
    # separador cuando NO está pegado a otra letra. Esto es necesario porque
    # el prefijo del QR (que se va a descartar de todos modos) a veces trae
    # esas letras por casualidad como parte de su texto (ej: un prefijo que
    # contenga "TOSHIBA", "AUTO", etc.) y no debe partir el código en dos.
    # Los dígitos sí pueden estar pegados a TO sin problema (caso handheld).
    texto_normalizado = re.sub(r'(?<![A-Z])TO(?![A-Z])', ' TO ', texto_plano)
    texto_normalizado = re.sub(r"\s*(-|')\s*", ' TO ', texto_normalizado)
    texto_normalizado = re.sub(r'\s*,\s*', ' ', texto_normalizado)
    texto_normalizado = " ".join(texto_normalizado.split())

    # 3. Ahora que todo es "CÓDIGO TO CÓDIGO", separamos por espacios
    piezas_raw = texto_normalizado.split()

    # Colapsamos TOs consecutivos que hayan quedado pegados uno tras otro
    # (puede pasar si el texto trae varios separadores seguidos)
    piezas = []
    for p in piezas_raw:
        if p == 'TO' and piezas and piezas[-1] == 'TO':
            continue
        piezas.append(p)

    n = len(piezas)
    i = 0

    # 4. CASO ESPECIAL: el texto empieza con "TO" seguido directo de DOS
    # números, sin otro TO entre ellos (ej: "TO 1234567890123 1234567890127").
    # Aquí el "TO" no tiene un código antes que le sirva de inicio, así que
    # se interpreta como: el primer número es el inicio del rango y el
    # segundo es el fin.
    if n >= 3 and piezas[0] == 'TO':
        num1 = extraer_numero_serie(piezas[1])
        num2 = extraer_numero_serie(piezas[2])
        if num1 is not None and num2 is not None:
            rango = expandir_rango_series(piezas[1], piezas[2])
            series_totales.extend(rango)
            i = 3

    # 5. Procesamos el resto pieza por pieza buscando el "TO"
    while i < n:
        if i + 2 < n and piezas[i + 1] == 'TO':
            # Es un rango: se expande usando solo la parte numérica de
            # cada extremo (las letras del QR se descartan)
            rango = expandir_rango_series(piezas[i], piezas[i + 2])
            series_totales.extend(rango)
            i += 3  # Saltamos código, TO y código
        else:
            # Es un código individual: igual se guarda solo su parte numérica
            if piezas[i] != 'TO':
                numero = extraer_numero_serie(piezas[i])
                if numero is not None:
                    series_totales.append(numero)
            i += 1

    return list(dict.fromkeys(series_totales))

def config_pdfkit():
    """Configuración de pdfkit. La ruta de wkhtmltopdf se toma de WKHTMLTOPDF_PATH (.env);
    si no está, se busca en el PATH y al final la ruta típica de Windows."""
    import shutil
    import pdfkit
    ruta = (os.getenv('WKHTMLTOPDF_PATH')
            or shutil.which('wkhtmltopdf')
            or r"C:\Program Files\wkhtmltopdf\bin\wkhtmltopdf.exe")
    return pdfkit.configuration(wkhtmltopdf=ruta)


def url_publica(ruta):
    """URL absoluta para QR y enlaces. Usa URL_PUBLICA del .env (dominio con el que el
    servidor es accesible desde fuera) y, si no está definida, la del request actual."""
    base = os.getenv('URL_PUBLICA') or request.host_url
    return base.rstrip('/') + ruta


def enviar_correo_alerta_auditoria(orden_surtido, cuerpo_html_procesado, correo_destino):
    remitente = os.getenv("EMAIL_REMITENTE")
    password = os.getenv("EMAIL_PASSWORD")

    mensaje = MIMEMultipart()
    mensaje['From'] = remitente
    mensaje['To'] = correo_destino
    mensaje['Subject'] = f"[Alertas Logística] ⚠️ Faltantes reportados en Orden #{orden_surtido}"

    mensaje.attach(MIMEText(cuerpo_html_procesado, 'html'))

    try:
        servidor = smtplib.SMTP('smtp.gmail.com', 587)
        servidor.starttls()
        servidor.login(remitente, password)
        servidor.sendmail(remitente, correo_destino, mensaje.as_string())
        print(f"✅ ¡Correo enviado a {correo_destino} para la orden {orden_surtido}!")
    except Exception as e:
        print(f"❌ Error al enviar correo a {correo_destino}: {e}")
    finally:
        try:
            servidor.quit()
        except:
            pass