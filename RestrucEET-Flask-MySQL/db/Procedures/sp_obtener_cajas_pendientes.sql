CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_cajas_pendientes`(
    IN p_id_order INT
)
BEGIN
    SELECT COUNT(*) as pendientes 
    FROM pedido_cajas_surtido 
    WHERE id_order = p_id_order 
		AND estado IN ('ABIERTA', 'PENDIENTE')
        AND total_esperado > 0;
END