CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_actualizar_tipo_caja_surtido`(
    IN p_id_catalogo INT,
    IN p_id_pedido_caja INT
)
BEGIN
    UPDATE pedido_cajas_surtido 
    SET id_catalogo_caja = p_id_catalogo 
    WHERE id = p_id_pedido_caja;
END