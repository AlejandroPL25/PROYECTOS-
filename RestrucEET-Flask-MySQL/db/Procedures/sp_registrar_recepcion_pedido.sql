-- Guarda quién recibió el pedido y la fecha de entrega.
CREATE PROCEDURE `sp_registrar_recepcion_pedido`(IN p_order_id INT, IN p_recibido_por VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE orders
    SET recibido_por = p_recibido_por,
        fecha_entrega = NOW()
    WHERE id = p_order_id;
END