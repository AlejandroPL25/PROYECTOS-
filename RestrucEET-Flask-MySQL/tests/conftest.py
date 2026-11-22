"""
Pruebas de integración contra una base MySQL real.

Se crea una base temporal con db/esquema.sql + db/rutinas.sql + db/datos_demo.sql
usando el cliente `mysql`, y se borra al terminar. Configuración por variables de entorno:

    TEST_DB_HOST (127.0.0.1)  TEST_DB_PORT (3306)  TEST_DB_USER (root)  TEST_DB_PASSWORD
    TEST_DB_NAME (restruceet_pruebas)

Si no hay servidor MySQL disponible, las pruebas se omiten.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ))

CFG = {
    "host": os.getenv("TEST_DB_HOST", "127.0.0.1"),
    "port": os.getenv("TEST_DB_PORT", "3306"),
    "user": os.getenv("TEST_DB_USER", "root"),
    "password": os.getenv("TEST_DB_PASSWORD", ""),
    "database": os.getenv("TEST_DB_NAME", "restruceet_pruebas"),
}

# La app lee su configuración del entorno: se apunta a la base de pruebas.
os.environ.update({
    "DB_HOST": CFG["host"], "DB_USER": CFG["user"], "DB_PASSWORD": CFG["password"],
    "DB_NAME": CFG["database"],
    "FLASK_SECRET_KEY": "clave-de-pruebas",
    "JWT_SECRET_KEY": "jwt-clave-de-pruebas-con-longitud-suficiente-32b",
    "JWT_REFRESH_SECRET_KEY": "jwt-refresh-clave-de-pruebas-longitud-suficiente",
    "TOKEN_ENCRYPT_KEY": "Gj0rI8vjQjv1JVqJ0w3c0b7m9Hk3wQ2k5v8x1y4z7A0=",
})


def _mysql(sql_o_archivo, base=None):
    cmd = ["mysql", "--default-character-set=utf8mb4", f"-h{CFG['host']}", f"-P{CFG['port']}",
           f"-u{CFG['user']}"]
    if CFG["password"]:
        cmd.append(f"-p{CFG['password']}")
    if base:
        cmd.append(base)
    entrada = Path(sql_o_archivo).read_text(encoding="utf-8") if str(sql_o_archivo).endswith(".sql") else sql_o_archivo
    r = subprocess.run(cmd, input=entrada, capture_output=True, text=True)
    errores = [l for l in r.stderr.splitlines() if "Using a password" not in l]
    if r.returncode != 0:
        raise RuntimeError("\n".join(errores))


@pytest.fixture(scope="session", autouse=True)
def base_de_pruebas():
    if shutil.which("mysql") is None:
        pytest.skip("No se encontró el cliente mysql")
    base = CFG["database"]
    try:
        _mysql(f"DROP DATABASE IF EXISTS `{base}`; CREATE DATABASE `{base}`;")
    except RuntimeError as e:
        pytest.skip(f"No hay servidor MySQL disponible: {e}")
    for archivo in ("esquema.sql", "rutinas.sql", "datos_demo.sql"):
        _mysql(RAIZ / "db" / archivo, base)
    yield
    _mysql(f"DROP DATABASE IF EXISTS `{base}`;")


@pytest.fixture
def conexion():
    """Conexión con transacción que se revierte al final de cada prueba."""
    from db.db import conectar_db
    conn = conectar_db()
    yield conn
    conn.rollback()
    conn.close()


@pytest.fixture
def cursor(conexion):
    cur = conexion.cursor(dictionary=True)
    yield cur
    cur.close()


@pytest.fixture(scope="session")
def app():
    os.chdir(RAIZ)
    import main
    main.app.config.update(TESTING=True)
    return main.app


def iniciar_sesion(app, correo, contrasena="Demo1234!"):
    cliente = app.test_client()
    respuesta = cliente.post("/login", data={"correo": correo, "contrasena": contrasena})
    return cliente, respuesta
