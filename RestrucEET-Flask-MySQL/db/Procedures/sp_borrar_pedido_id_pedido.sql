CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_borrar_pedido_id_pedido`(
	in p_id int
)
BEGIN
	SET FOREIGN_KEY_CHECKS = 0;
		delete from orders 
		where id = p_id;
	SET FOREIGN_KEY_CHECKS = 1;
END