CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_insert_comentario`(
in p_order_id int,
in p_id_admin int,
in p_id_operador int,
in p_contenido text
)
BEGIN
	insert into comentarios ( order_id,  contenido , id_admin, id_operador)
    values (p_order_id, p_contenido ,p_id_admin, p_id_operador);
END