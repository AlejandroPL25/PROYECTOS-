CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_todas_incidencias_producto`()
BEGIN
    SELECT 
        id,
        order_id,
        orden_surtido,  
        sku,
        series_code,
        tipo,
        descripcion,
        created_at
    FROM product_incidencias
    ORDER BY created_at DESC;
END