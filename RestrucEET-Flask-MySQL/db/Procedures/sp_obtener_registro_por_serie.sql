-- Ubicación (caja, UPC) de una serie dentro de un pedido.
CREATE PROCEDURE `sp_obtener_registro_por_serie`(IN p_series_code VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_order_id INT)
BEGIN
    SELECT id_pedido_caja, upc
    FROM registration
    WHERE series_code = p_series_code
      AND order_id = p_order_id;
END