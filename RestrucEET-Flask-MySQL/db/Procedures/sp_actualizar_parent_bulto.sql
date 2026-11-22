CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_actualizar_parent_bulto`(    
	IN p_parent_id INT,
    IN p_bulto_id INT)
BEGIN
 UPDATE pedido_cajas_surtido 
    SET parent_bulto_id = p_parent_id
    WHERE id = p_bulto_id;
END