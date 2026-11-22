-- Última auditoría registrada de un pedido.
CREATE PROCEDURE `sp_obtener_ultima_auditoria_pedido`(IN p_order_id INT)
BEGIN
    SELECT id, motivo, fecha_modificacion
    FROM auditorias_modificaciones
    WHERE order_id = p_order_id
    ORDER BY fecha_modificacion DESC
    LIMIT 1;
END