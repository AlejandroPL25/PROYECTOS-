CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_incidencias_pedido`(IN p_order_id INT)
BEGIN
    SELECT 
        tipo,
        descripcion,
        created_at
    FROM order_incidencias
    WHERE order_id = p_order_id
    ORDER BY created_at DESC;
END