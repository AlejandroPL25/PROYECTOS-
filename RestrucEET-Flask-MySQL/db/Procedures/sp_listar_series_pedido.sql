-- Series escaneadas de un pedido.
CREATE PROCEDURE `sp_listar_series_pedido`(IN p_order_id INT)
BEGIN
    SELECT upc, series_code, status
    FROM registration
    WHERE order_id = p_order_id
    ORDER BY series_code;
END