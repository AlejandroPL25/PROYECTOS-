CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_comentarios_incidencia`(IN p_order_id INT)
BEGIN
	SELECT
    ci.order_id,
    ci.descripcion,
    ci.created_at,
    op.nombre AS operador_nombre
    from order_incidencias ci
	LEFT JOIN operadores op ON ci.id_operador = op.id
	WHERE ci.order_id = p_order_id
    ORDER BY ci.created_at DESC;
END