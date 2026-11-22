CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_contar_incidencias_pedido`(
    IN p_id_order INT
)
BEGIN
    SELECT COUNT(*) as total 
    FROM registration 
    WHERE order_id = p_id_order AND status = 'No surtido';
END