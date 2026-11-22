"""Comportamiento de los procedimientos almacenados (sobre los datos de db/datos_demo.sql)."""
import json

from db.db import sp_todos, sp_uno, obtener_sucursal_admin


def test_sp_uno_regresa_none_si_no_hay_filas(cursor):
    assert sp_uno(cursor, "sp_obtener_pedido_por_id", [999999]) is None


def test_sp_seguido_de_otra_consulta_no_deja_resultados_pendientes(cursor):
    sp_uno(cursor, "sp_obtener_datos_operador", [1])
    # Si el helper no consumiera todos los result sets, esto fallaría con "Unread result found"
    assert sp_uno(cursor, "sp_obtener_pedido_por_id", [1])["orden_surtido"] == 90001


def test_sucursal_de_admin(cursor):
    assert obtener_sucursal_admin(cursor, 1) == "TODAS"
    assert obtener_sucursal_admin(cursor, 2) == "Guadalajara"


def test_filtro_por_sucursal(cursor):
    total = sp_uno(cursor, "sp_contar_pedidos_sucursal", ["TODAS"])["total"]
    cdmx = sp_uno(cursor, "sp_contar_pedidos_sucursal", ["CDMX"])["total"]
    gdl = sp_uno(cursor, "sp_contar_pedidos_sucursal", ["Guadalajara"])["total"]
    assert (total, cdmx) == (8, 1)
    assert cdmx + gdl == total


def test_operadores_por_sucursal_excluye_choferes(cursor):
    nombres = {o["nombre"] for o in sp_todos(cursor, "sp_listar_operadores_sucursal", ["Guadalajara"])}
    assert "Pedro" not in nombres          # es chofer
    assert {"Carlos", "Diana"} <= nombres


def test_pedido_por_orden_incluye_indice_de_status(cursor):
    pedido = sp_uno(cursor, "sp_obtener_pedido_por_orden_surtido", ["90006"])
    assert pedido["status"] == "Entregado"
    assert int(pedido["status_index"]) > 0


def test_series_existentes_con_lista_json(cursor):
    sp_todos(cursor, "sp_registrar_serie", [1, None, "SERIE-DEMO-1", "750100000001", 1])
    existentes = sp_todos(cursor, "sp_buscar_series_existentes",
                          [json.dumps(["SERIE-DEMO-1", "NO-EXISTE"])])
    assert [r["series_code"] for r in existentes] == ["SERIE-DEMO-1"]
    assert sp_todos(cursor, "sp_buscar_series_existentes", [json.dumps([])]) == []


def test_buscador_de_tracking(cursor):
    filtros = [None, None, 90005, None, None, "2000-01-01 00:00:00", None]
    assert sp_uno(cursor, "sp_tracking_contar_ordenes", filtros)["total"] == 1
    por_guia = sp_todos(cursor, "sp_tracking_buscar_ordenes",
                        ["DEMO0000000001", None, None, None, None, "2000-01-01 00:00:00", None, 10, 0])
    assert [o["orden_surtido"] for o in por_guia] == [90005]


def test_ajustar_cantidad_solo_baja(cursor):
    # content id 1 = 5 mouses del pedido 1 (datos demo)
    sp_todos(cursor, "sp_ajustar_cantidad_content", [1, 50])
    assert sp_uno(cursor, "sp_obtener_content_por_id", [1])["amount"] == 5
    sp_todos(cursor, "sp_ajustar_cantidad_content", [1, 3])
    assert sp_uno(cursor, "sp_obtener_content_por_id", [1])["amount"] == 3


def test_tiempo_pausado_se_acumula(cursor):
    sp_todos(cursor, "sp_sumar_tiempo_pausado", [1, 30])
    sp_todos(cursor, "sp_sumar_tiempo_pausado", [1, 15])
    assert sp_uno(cursor, "sp_obtener_pedido_por_id", [1])["tiempo_pausado_segundos"] == 45


def test_marcar_orden_entregada_con_fecha_de_paqueteria(cursor):
    sp_todos(cursor, "sp_marcar_orden_entregada", ["90005", "2026-08-05 10:00:00"])
    pedido = sp_uno(cursor, "sp_obtener_pedido_por_orden_surtido", ["90005"])
    assert pedido["status"] == "Entregado"
    assert str(pedido["fecha_entrega"]) == "2026-08-05 10:00:00"


def test_incidencia_de_envio_se_reemplaza(cursor):
    sp_todos(cursor, "sp_guardar_incidencia_envio", [2, "Primera"])
    sp_todos(cursor, "sp_guardar_incidencia_envio", [2, "Actualizada"])
    assert sp_uno(cursor, "sp_obtener_incidencia_envio", [2])["descripcion"] == "Actualizada"


def test_sumar_puntaje_reporta_filas_afectadas(cursor):
    assert sp_uno(cursor, "sp_sumar_puntaje_operador", [1, 10])["filas_afectadas"] == 1
    assert sp_uno(cursor, "sp_sumar_puntaje_operador", [999, 10])["filas_afectadas"] == 0


def test_puntaje_calculado_por_trigger(cursor):
    # El trigger de products calcula el puntaje según el volumen del producto
    assert sp_uno(cursor, "sp_obtener_puntaje_por_sku", ["DEMO-SIL-01"])["puntaje_val"] >= 1


def test_pedidos_por_area_usa_lista_de_clientes_express(cursor):
    """El área E-commerce ve marketplaces y los clientes express configurados (CLIENTES_EXPRESS)."""
    def ordenes(area, express):
        cursor.callproc("sp_operador_ver_pedidos_resumen", [area, "Guadalajara", json.dumps(express)])
        filas = [f for r in cursor.stored_results() for f in r.fetchall()]
        return {f["orden_surtido"] for f in filas}

    assert 90003 in ordenes("E-commerce", [])          # "Mercado Libre" por nombre
    assert 90001 not in ordenes("E-commerce", [])
    assert 90001 in ordenes("E-commerce", ["1001"])    # cliente 1001 configurado como express
    assert 90001 not in ordenes("General", ["1001"])
    assert ordenes("Ambas", []) >= ordenes("General", []) | ordenes("E-commerce", [])
