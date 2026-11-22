-- Pedido completo por número de orden de surtido. Genérico.
CREATE PROCEDURE `sp_obtener_pedido_por_orden_surtido`(IN p_orden_surtido VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT o.*, (o.status + 0) AS status_index
    FROM orders o
    WHERE o.orden_surtido = p_orden_surtido
    LIMIT 1;
END