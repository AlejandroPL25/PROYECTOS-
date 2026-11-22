import os
import threading
import mysql.connector
from dotenv import load_dotenv


load_dotenv() # Carga variables de entorno desde un archivo .env
semaforo_pdf = threading.Semaphore(3)  # Semáforo para controlar el acceso a la generación de PDFs

# Configuración de la base de datos usando variables de entorno
dbconfig = {
    "host": os.getenv("DB_HOST"),
    "user": os.getenv("DB_USER"),
    "password": os.getenv("DB_PASSWORD"),
    "database": os.getenv("DB_NAME"),
    "charset": "utf8mb4",
    "collation": "utf8mb4_unicode_ci",
}

# Función conectar_db() que creará una conexión directa, nueva y limpia cada vez
def conectar_db():
    try:
        # Ya no usamos el pool, nos conectamos directamente al motor de MySQL
        return mysql.connector.connect(**dbconfig)
    except Exception as e:
        print(f"Error al conectar a la base de datos: {e}")
        return None


# ==============================================================================
# Helpers genéricos para procedimientos almacenados
# ------------------------------------------------------------------------------
# Toda lectura a la base pasa por un SP: la aplicación no arma SQL en línea.
# Ambas funciones consumen TODOS los result sets que devuelve el SP para que la
# conexión quede limpia (evita el error "Unread result found" en el siguiente
# execute/callproc del mismo cursor).
# ==============================================================================
def sp_todos(cursor, nombre_sp, params=None):
    """Ejecuta un SP y regresa todas las filas de su primer result set."""
    cursor.callproc(nombre_sp, list(params or []))
    filas = None
    for resultado in cursor.stored_results():
        datos = resultado.fetchall()
        if filas is None:
            filas = datos
    return filas or []


def sp_uno(cursor, nombre_sp, params=None):
    """Ejecuta un SP y regresa la primera fila de su primer result set (o None)."""
    filas = sp_todos(cursor, nombre_sp, params)
    return filas[0] if filas else None


def obtener_sucursal_admin(cursor, admin_id, por_defecto='Guadalajara'):
    """Sucursal del administrador; si no tiene asignada se usa la de por defecto."""
    fila = sp_uno(cursor, 'sp_obtener_sucursal_admin', [admin_id])
    return fila['sucursal'] if fila and fila.get('sucursal') else por_defecto
