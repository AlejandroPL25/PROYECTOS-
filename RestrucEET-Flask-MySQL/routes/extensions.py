from flask_caching import Cache
from flask import request
from flask_login import current_user

# Esto crea el objeto vacío para que todos tus archivos puedan usarlo
cache = Cache()

def cache_por_sesion():
    """
    Genera una llave de caché única para cada usuario y URL.
    Evita que las sesiones se mezclen entre diferentes operadores o dispositivos.
    """
    # Verificamos si el usuario tiene una sesión activa con Flask-Login
    if current_user.is_authenticated:
        # Usamos request.url (incluye parámetros como ?page=2) para evitar errores de paginación
        return f"usuario_{current_user.id}_{request.url}"
    
    # Si la ruta es pública o no hay sesión, se guarda por la URL de forma normal
    return request.url