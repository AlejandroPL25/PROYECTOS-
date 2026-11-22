-- Pedido completo por id interno. Genérico.
CREATE PROCEDURE `sp_obtener_pedido_por_id`(IN p_order_id INT)
BEGIN
    SELECT o.*, (o.status + 0) AS status_index
    FROM orders o
    WHERE o.id = p_order_id;
END