CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_borrar_registros_id_pedido`(
	in p_order_id int
)
BEGIN
	
    delete from registration 
    where order_id = p_order_id;
END