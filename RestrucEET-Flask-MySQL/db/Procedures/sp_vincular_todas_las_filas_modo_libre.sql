CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_vincular_todas_las_filas_modo_libre`(    
	IN p_bulto_id INT,
    IN p_master_id INT,
    IN p_order_id INT)
BEGIN
UPDATE content 
    SET id_pedido_caja = p_bulto_id, id_caja_master = p_master_id
    WHERE id_order = p_order_id;
END