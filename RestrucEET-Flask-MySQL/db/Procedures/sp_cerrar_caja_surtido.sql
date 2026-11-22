-- Cierra una caja/pallet (genérico para los distintos flujos de cierre).
CREATE PROCEDURE `sp_cerrar_caja_surtido`(IN p_id INT, IN p_restar_esperado INT, IN p_registrar_cierre TINYINT)
BEGIN
    -- p_restar_esperado: piezas a descontar de total_esperado (0/NULL = no cambia)
    -- p_registrar_cierre: 1 = guardar la fecha de cierre (closed_at)
    UPDATE pedido_cajas_surtido
    SET estado = 'CERRADA',
        total_esperado = total_esperado - IFNULL(p_restar_esperado, 0),
        closed_at = IF(p_registrar_cierre = 1, NOW(), closed_at)
    WHERE id = p_id;
END