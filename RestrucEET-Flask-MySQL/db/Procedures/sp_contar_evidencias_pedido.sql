-- Cantidad de evidencias de un tipo para un pedido.
CREATE PROCEDURE `sp_contar_evidencias_pedido`(IN p_order_id INT, IN p_tipo VARCHAR(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT COUNT(*) AS total
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND tipo = p_tipo;
END