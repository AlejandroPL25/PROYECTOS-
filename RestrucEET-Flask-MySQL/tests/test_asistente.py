"""Pruebas del asistente de ayuda con IA.

La API de Anthropic se sustituye por un cliente falso que devuelve respuestas guionizadas,
así que las pruebas no gastan créditos ni requieren red; lo que se valida es el flujo:
herramientas, permisos por rol y sucursal, bitácora, límite de uso e inyección del widget.
"""
import json
from types import SimpleNamespace

import pytest

from conftest import iniciar_sesion
from routes.asistente import asistente as modulo
from routes.asistente import motor


# --------------------------------------------------------------------------- cliente falso
def _texto(t):
    return SimpleNamespace(type="text", text=t)


def _herramienta(nombre, entrada, id_="toolu_1"):
    return SimpleNamespace(type="tool_use", name=nombre, input=entrada, id=id_)


def _resp(bloques, stop):
    return SimpleNamespace(content=bloques, stop_reason=stop,
                           usage=SimpleNamespace(input_tokens=100, output_tokens=20))


class ClienteFalso:
    """Imita client.messages.create. Si el guion pide una herramienta, la segunda respuesta
    repite como texto el resultado que recibió, para poder revisarlo en la prueba."""

    def __init__(self, herramienta=None):
        self.herramienta = herramienta
        self.llamadas = []
        self.messages = self

    def create(self, **kwargs):
        self.llamadas.append(kwargs)
        ultimo = kwargs["messages"][-1]["content"]
        if self.herramienta and isinstance(ultimo, str):
            nombre, entrada = self.herramienta
            return _resp([_herramienta(nombre, entrada)], "tool_use")
        if isinstance(ultimo, list):
            return _resp([_texto("RESULTADO:" + ultimo[0]["content"])], "end_turn")
        return _resp([_texto("Presiona **Auditar** en Pedidos Disponibles.")], "end_turn")


@pytest.fixture
def con_ia(monkeypatch):
    """Activa el asistente con un cliente falso y limpia el límite de uso."""
    monkeypatch.setenv("ANTHROPIC_API_KEY", "clave-falsa-de-pruebas")
    modulo.cache.clear()

    def instalar(herramienta=None):
        cliente = ClienteFalso(herramienta)
        monkeypatch.setattr(modulo, "crear_cliente", lambda: cliente)
        return cliente
    return instalar


def preguntar(cliente_http, mensaje="¿Cómo audito un pedido?", **extra):
    cuerpo = {"mensaje": mensaje, "historial": [], "pagina": "/operador/pedidos", **extra}
    return cliente_http.post("/asistente/api/preguntar", json=cuerpo)


def resultado_herramienta(respuesta):
    texto = respuesta.get_json()["respuesta"]
    assert texto.startswith("RESULTADO:")
    return json.loads(texto[len("RESULTADO:"):])


# --------------------------------------------------------------------------- API
def test_sin_clave_responde_503(app, monkeypatch):
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    assert preguntar(cliente).status_code == 503


def test_requiere_sesion(app):
    r = app.test_client().post("/asistente/api/preguntar", json={"mensaje": "hola"})
    assert r.status_code in (302, 401)


def test_estado_entrega_sugerencias_por_rol(app, con_ia):
    for correo, rol in [("admin@demo.local", "admin"), ("operador@demo.local", "operador"),
                        ("chofer@demo.local", "chofer")]:
        cliente, _ = iniciar_sesion(app, correo)
        datos = cliente.get("/asistente/api/estado").get_json()
        assert datos["configurado"] is True and datos["rol"] == rol and datos["sugerencias"]


def test_pregunta_vacia_o_larga(app, con_ia):
    con_ia()
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    assert preguntar(cliente, "   ").status_code == 400
    assert preguntar(cliente, "x" * (motor.MAX_CARACTERES_MENSAJE + 1)).status_code == 400


def test_respuesta_simple_y_manual_en_system(app, con_ia):
    falso = con_ia()
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    r = preguntar(cliente)
    assert r.status_code == 200
    assert "Auditar" in r.get_json()["respuesta"]
    system = falso.llamadas[0]["system"]
    texto_system = " ".join(b["text"] for b in system)
    assert "Báscula" in texto_system                        # manual del operador incluido
    assert "Pedidos Disponibles" in texto_system or "pedidos" in texto_system.lower()
    assert system[0].get("cache_control") == {"type": "ephemeral"}
    nombres = {h["name"] for h in falso.llamadas[0]["tools"]}
    assert nombres == {"consultar_pedido", "resumen_mis_pedidos"}


def test_operador_consulta_pedido_con_siguiente_paso(app, con_ia):
    con_ia(("consultar_pedido", {"orden_surtido": "90001"}))
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    datos = resultado_herramienta(preguntar(cliente, "¿En qué paso va el 90001?"))
    assert datos["encontrado"] is True
    assert datos["pedido"]["piezas_totales"] == 15
    assert "auditar" in datos["pedido"]["siguiente_paso"].lower()


def test_admin_de_guadalajara_no_ve_pedido_de_cdmx(app, con_ia):
    con_ia(("consultar_pedido", {"orden_surtido": "90007"}))
    cliente, _ = iniciar_sesion(app, "logistica@demo.local")
    assert resultado_herramienta(preguntar(cliente))["encontrado"] is False


def test_admin_general_si_ve_pedido_de_cdmx(app, con_ia):
    con_ia(("consultar_pedido", {"orden_surtido": "90007"}))
    cliente, _ = iniciar_sesion(app, "admin@demo.local")
    assert resultado_herramienta(preguntar(cliente))["encontrado"] is True


def test_chofer_solo_ve_sus_ordenes_y_campos_limitados(app, con_ia):
    con_ia(("consultar_pedido", {"orden_surtido": "90005"}))
    cliente, _ = iniciar_sesion(app, "chofer@demo.local")
    assert resultado_herramienta(preguntar(cliente))["encontrado"] is False   # no asignada

    con_ia(("consultar_pedido", {"orden_surtido": "90006"}))
    datos = resultado_herramienta(preguntar(cliente))
    assert datos["encontrado"] is True
    assert "empacador" not in datos["pedido"] and "piezas_totales" not in datos["pedido"]


def test_herramienta_de_otro_rol_es_rechazada(app, con_ia):
    con_ia(("resumen_operacion", {}))
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    assert "error" in resultado_herramienta(preguntar(cliente))


def test_resumen_de_operacion_para_admin(app, con_ia):
    con_ia(("resumen_operacion", {}))
    cliente, _ = iniciar_sesion(app, "admin@demo.local")
    datos = resultado_herramienta(preguntar(cliente))
    assert datos["sucursal"] == "TODAS" and datos["resumen"]


def test_resumen_de_mis_pedidos_para_operador(app, con_ia):
    con_ia(("resumen_mis_pedidos", {}))
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    datos = resultado_herramienta(preguntar(cliente))
    assert datos["total"] >= 1 and isinstance(datos["por_estatus"], dict)


def test_limite_de_preguntas_por_minuto(app, con_ia):
    con_ia()
    cliente, _ = iniciar_sesion(app, "empaque@demo.local")
    codigos = [preguntar(cliente).status_code for _ in range(modulo.LIMITE_POR_MINUTO + 1)]
    assert codigos[-1] == 429 and all(c == 200 for c in codigos[:-1])


def test_error_de_la_api_responde_502_y_se_registra(app, con_ia, monkeypatch, cursor):
    def falla():
        raise RuntimeError("sin red")
    monkeypatch.setattr(modulo, "crear_cliente", falla)
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    assert preguntar(cliente, "pregunta que falla").status_code == 502
    filas = modulo.sp_todos(cursor, "sp_asistente_listar_consultas", [5])
    assert any(f["pregunta"] == "pregunta que falla" and f["exito"] == 0 for f in filas)


def test_bitacora_registra_y_solo_la_ve_el_admin(app, con_ia):
    con_ia()
    cliente, _ = iniciar_sesion(app, "operador@demo.local")
    preguntar(cliente, "¿Dónde subo las fotos antes del pesaje?")
    assert cliente.get("/admin/asistente").status_code == 302

    admin, _ = iniciar_sesion(app, "admin@demo.local")
    r = admin.get("/admin/asistente")
    assert r.status_code == 200
    assert "Dónde subo las fotos antes del pesaje" in r.get_data(as_text=True)


# --------------------------------------------------------------------------- widget
def test_widget_se_inyecta_en_pantallas_internas(app, con_ia):
    cliente, _ = iniciar_sesion(app, "admin@demo.local")
    html = cliente.get("/admin/").get_data(as_text=True)
    assert "js/asistente/asistente.js" in html and "css/asistente/asistente.css" in html


def test_widget_no_aparece_sin_clave_ni_en_login(app, monkeypatch):
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)
    cliente, _ = iniciar_sesion(app, "admin@demo.local")
    assert "asistente.js" not in cliente.get("/admin/").get_data(as_text=True)
    monkeypatch.setenv("ANTHROPIC_API_KEY", "clave-falsa")
    assert "asistente.js" not in app.test_client().get("/login").get_data(as_text=True)


def test_widget_no_se_inyecta_en_pantallas_de_impresion(app, con_ia):
    """Las pantallas que se imprimen o se convierten a PDF no deben llevar el botón."""
    from flask import Response
    from flask_login import login_user
    import main
    usuario = main.load_user("admin-1")
    for ruta, esperado in [("/admin/api/generarPDF/90001", False), ("/operador/imprimir_etiqueta/1", False),
                           ("/admin/pedidos", True)]:
        with app.test_request_context(ruta):
            login_user(usuario)
            r = modulo.inyectar_widget(Response("<html><body>x</body></html>", mimetype="text/html"))
            assert ("asistente.js" in r.get_data(as_text=True)) is esperado, ruta


# --------------------------------------------------------------------------- lógica pura
@pytest.mark.parametrize("pedido,esperado", [
    ({"status": "Pendiente", "auditado": 0}, "auditar"),
    ({"status": "Pendiente", "auditado": 1, "cajas_total": 0}, "surtir"),
    ({"status": "Surtiendo", "auditado": 1, "cajas_total": 1, "piezas_totales": 10, "piezas_escaneadas": 4}, "4 de 10"),
    ({"status": "Surtiendo", "auditado": 1, "cajas_total": 1, "piezas_totales": 5, "piezas_escaneadas": 5,
      "fotos_antes": 0}, "fotos antes"),
    ({"status": "Surtiendo", "auditado": 1, "cajas_total": 1, "piezas_totales": 5, "piezas_escaneadas": 5,
      "fotos_antes": 2, "cajas_sin_validar_peso": 1}, "báscula"),
    ({"status": "Surtiendo", "auditado": 1, "cajas_total": 1, "piezas_totales": 5, "piezas_escaneadas": 5,
      "fotos_antes": 2, "tipo_origen": "ecommerce"}, "cierre express"),
    ({"status": "Surtiendo", "solicitudes_pendientes": 1}, "autorización"),
    ({"status": "Enviado"}, "ruta"),
    ({"status": "Cancelado"}, "cancelado"),
])
def test_siguiente_paso(pedido, esperado):
    assert esperado in motor.siguiente_paso(pedido).lower()


def test_limpiar_historial_alterna_roles_y_quita_pregunta_final():
    historial = [{"rol": "asistente", "texto": "Hola"}, {"rol": "usuario", "texto": "a"},
                 {"rol": "usuario", "texto": "b"}, {"rol": "asistente", "texto": "c"},
                 {"rol": "usuario", "texto": "pendiente"}, {"rol": "sistema", "texto": "x"}, "basura"]
    mensajes = motor.limpiar_historial(historial)
    assert [m["role"] for m in mensajes] == ["user", "assistant"]
    assert mensajes[0]["content"] == "a\nb"
