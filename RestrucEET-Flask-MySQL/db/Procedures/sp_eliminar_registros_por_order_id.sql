CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_eliminar_registros_por_order_id`(in p_order_id int)
BEGIN
delete  from registration
where order_id= p_order_id;
END