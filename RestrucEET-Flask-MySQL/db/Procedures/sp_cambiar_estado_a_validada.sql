CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_cambiar_estado_a_validada`(
    IN p_id_pedido_caja INT
)
BEGIN
    UPDATE pedido_cajas_surtido 
    SET estado = 'VALIDADA' 
    WHERE id = p_id_pedido_caja;
END