CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_insertar_incidencia_producto`(
    IN p_series_code VARCHAR(13),
    IN p_order_id INT,
    IN p_orden_surtido INT,
    IN p_sku VARCHAR(32),
    IN p_tipo VARCHAR(50),
    IN p_descripcion TEXT
)
BEGIN
    INSERT INTO product_incidencias (
        series_code,
        order_id,
        orden_surtido,
        sku,
        tipo,
        descripcion
    )
    VALUES (
        p_series_code,
        p_order_id,
        p_orden_surtido,
        p_sku,
        p_tipo,
        p_descripcion
    );
END