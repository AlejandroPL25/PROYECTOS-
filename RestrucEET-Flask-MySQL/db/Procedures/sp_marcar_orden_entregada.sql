-- Marca una orden como entregada con la fecha de la paquetería.
CREATE PROCEDURE `sp_marcar_orden_entregada`(IN p_orden_surtido VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_fecha_entrega VARCHAR(40) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    -- p_fecha_entrega: fecha reportada por la paquetería (NULL = ahora)
    UPDATE orders
    SET status = 'Entregado',
        fecha_entrega = COALESCE(p_fecha_entrega, CURRENT_TIMESTAMP)
    WHERE orden_surtido = p_orden_surtido
      AND status <> 'Entregado';
END