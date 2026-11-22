"""
Migración única: convierte a hash las contraseñas que sigan en texto plano.

Uso (desde la raíz del proyecto, con el .env configurado):
    1. Ejecutar db/migraciones/001_contrasenas_hash.sql (amplía la columna a 255).
    2. python -m db.migraciones.hashear_contrasenas

Es seguro correrlo varias veces: las contraseñas que ya tienen hash se omiten.
"""
from werkzeug.security import generate_password_hash

from db.db import conectar_db, sp_todos

# Prefijos de los formatos que genera werkzeug (scrypt por defecto, pbkdf2 en versiones viejas)
PREFIJOS_HASH = ("scrypt:", "pbkdf2:")

TABLAS = [
    ("administradores", "sp_listar_credenciales_admin", "sp_actualizar_contrasena_admin"),
    ("operadores", "sp_listar_credenciales_operador", "sp_actualizar_contrasena_operador"),
]


def migrar():
    conn = conectar_db()
    if conn is None:
        raise SystemExit("No se pudo conectar a la base de datos (revisa el .env).")
    cursor = conn.cursor(dictionary=True)
    try:
        for tabla, sp_listar, sp_actualizar in TABLAS:
            migradas = 0
            for usuario in sp_todos(cursor, sp_listar):
                actual = usuario["contrasena"] or ""
                if not actual or actual.startswith(PREFIJOS_HASH):
                    continue
                sp_todos(cursor, sp_actualizar, [usuario["id"], generate_password_hash(actual)])
                migradas += 1
            print(f"{tabla}: {migradas} contraseña(s) convertidas a hash")
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        cursor.close()
        conn.close()


if __name__ == "__main__":
    migrar()
