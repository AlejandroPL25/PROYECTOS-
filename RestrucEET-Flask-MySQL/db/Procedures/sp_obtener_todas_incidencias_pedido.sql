CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_todas_incidencias_pedido`()
BEGIN
    SELECT 
        id,
        order_id,
        tipo,
        descripcion,
        created_at
    FROM order_incidencias
    ORDER BY created_at DESC;
END