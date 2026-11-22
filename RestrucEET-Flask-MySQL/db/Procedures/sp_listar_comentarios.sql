CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_listar_comentarios`(IN p_order_id INT)
BEGIN
    SELECT 
        c.id,
        c.order_id,
        c.contenido,
        a.nombre AS admin_nombre,
        op.nombre AS operador_nombre,
        c.fecha
    FROM comentarios c
    LEFT JOIN administradores a ON c.id_admin = a.id
    LEFT JOIN operadores op ON c.id_operador = op.id
    WHERE c.order_id = p_order_id
    ORDER BY c.fecha DESC;
END