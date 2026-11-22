CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_incidencias_producto`(IN p_order_id int)
BEGIN
    SELECT *
    FROM product_incidencias
    WHERE order_id = p_order_id
    ORDER BY created_at DESC;
END