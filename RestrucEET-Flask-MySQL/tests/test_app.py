"""Pruebas de la aplicación Flask: login con hash, redirección por rol y pantallas principales."""
import pytest

from conftest import iniciar_sesion

USUARIOS = {
    "admin@demo.local": "/admin/",
    "logistica@demo.local": "/admin/logistica",
    "ecommerce@demo.local": "/admin/ecommerce",
    "operador@demo.local": "/operador/",
    "chofer@demo.local": "/operador/",
}


@pytest.mark.parametrize("correo,destino", USUARIOS.items())
def test_login_redirige_segun_rol(app, correo, destino):
    _, respuesta = iniciar_sesion(app, correo)
    assert respuesta.status_code == 302
    assert respuesta.headers["Location"].endswith(destino)


def test_login_con_contrasena_incorrecta(app):
    _, respuesta = iniciar_sesion(app, "admin@demo.local", "incorrecta")
    assert respuesta.status_code == 200
    assert "incorrectos".encode() in respuesta.data


def test_login_correo_inexistente(app):
    _, respuesta = iniciar_sesion(app, "nadie@demo.local")
    assert respuesta.status_code == 200


def test_contrasena_en_texto_plano_no_permite_entrar(app, conexion):
    """Una contraseña sin migrar a hash nunca debe validar, aunque coincida."""
    import main
    from db.db import sp_todos
    cur = conexion.cursor(dictionary=True)
    sp_todos(cur, "sp_actualizar_contrasena_operador", [2, "texto-plano"])
    conexion.commit()
    try:
        assert main.validar_usuario("empaque@demo.local", "texto-plano") is None
    finally:
        from werkzeug.security import generate_password_hash
        sp_todos(cur, "sp_actualizar_contrasena_operador", [2, generate_password_hash("Demo1234!")])
        conexion.commit()


@pytest.mark.parametrize("ruta", [
    "/admin/", "/admin/incidencias", "/admin/ver_entregas_choferes", "/admin/pedidos/1",
    "/admin/detalle_entrega_evidencia/6", "/admin/incidencias/detalle/90005",
    "/admin/ecommerce/pedidos/ML-555001", "/vendedores/",
])
def test_pantallas_de_administrador_cargan(app, ruta):
    cliente, _ = iniciar_sesion(app, "admin@demo.local")
    assert cliente.get(ruta).status_code == 200


@pytest.mark.parametrize("ruta", ["/operador/auditoria/90005", "/operador/api/configurar_cajas/1"])
def test_pantallas_de_operador_cargan(app, ruta):
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    assert cliente.get(ruta).status_code == 200


@pytest.mark.parametrize("correo,pantalla", [
    ("operador@demo.local", "/operador/pedidos"),
    ("chofer@demo.local", "/chofer/"),
])
def test_menu_de_operador_envia_a_su_pantalla(app, correo, pantalla):
    cliente, _ = iniciar_sesion(app, correo)
    respuesta = cliente.get("/operador/", follow_redirects=True)
    assert respuesta.status_code == 200
    assert respuesta.request.path.startswith(pantalla)


def test_api_tracking_de_vendedores(app):
    cliente = app.test_client()
    datos = cliente.get("/api/tracking/orden?orden_surtido=90005").get_json()
    assert datos["orden_surtido"] == 90005
    assert datos["envio"]["paqueteria"] == "Estafeta"
    assert len(datos["incidencias"]) == 1


def test_pdf_de_etiqueta_de_orden(app):
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    respuesta = cliente.get("/operador/imprimir_pdf_orden/90001")
    assert respuesta.status_code == 200
    assert respuesta.headers["Content-Type"] == "application/pdf"
