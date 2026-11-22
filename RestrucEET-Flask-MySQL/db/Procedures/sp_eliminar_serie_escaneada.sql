CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_eliminar_serie_escaneada`(
    IN p_series_code VARCHAR(100),
    IN p_order_id INT,
    IN p_restar_inventario INT
)
BEGIN
    DECLARE v_upc VARCHAR(20);

    -- 1. Si el usuario eligió la opción de restar inventario, hacemos la búsqueda y el descuento
    IF p_restar_inventario = 1 THEN
        SELECT upc INTO v_upc 
        FROM registration 
        WHERE series_code = p_series_code 
          AND order_id = p_order_id 
        LIMIT 1;

        IF v_upc IS NOT NULL THEN
            -- Agregamos LIMIT 1 para que solo reste de un registro y no de todos
            UPDATE content 
            SET Amount = Amount - 1 
            WHERE id_order = p_order_id 
              AND upc = v_upc 
              AND Amount > 0
            LIMIT 1;
        END IF;
    END IF;

    -- 2. Siempre eliminamos definitivamente el registro de la serie escaneada
    DELETE FROM registration 
    WHERE series_code = p_series_code 
      AND order_id = p_order_id;
end