CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_incidencias_parcial`(
    IN p_order_id INT
)
BEGIN
    -- Incidencias de orden
    SELECT tipo, descripcion, created_at
    FROM order_incidencias
    WHERE order_id = p_order_id
      AND tipo <> 'Cancelacion Cliente'
    ORDER BY created_at ASC;

    -- Incidencias de producto
    SELECT sku, series_code, tipo, descripcion, created_at
    FROM product_incidencias
    WHERE order_id = p_order_id
      AND tipo <> 'Cancelacion Cliente'
    ORDER BY created_at ASC;

END