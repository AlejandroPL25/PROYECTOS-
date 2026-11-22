CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_crear_orden_ecommerce`(
    IN p_cliente VARCHAR(50),
    IN p_referencia VARCHAR(64),
    IN p_orden_surtido INT,
    IN p_warehouse INT,
    IN p_sku VARCHAR(32),
    IN p_cantidad INT
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_upc VARCHAR(13);
    DECLARE v_description TEXT;

    -- Buscar o crear orden
    SELECT id INTO v_order_id 
    FROM orders 
    WHERE orden_surtido = p_orden_surtido
    LIMIT 1;

    IF v_order_id IS NULL THEN
        INSERT INTO orders (
            cliente,
            referencia,
            orden_surtido,
            warehouse,
            status,
            tipo_origen,
            created_at
        )
        VALUES (
            p_cliente,
            p_referencia,
            p_orden_surtido,
            p_warehouse,
            'Pendiente',
            'ecommerce',
            NOW()
        );

        SET v_order_id = LAST_INSERT_ID();
    END IF;


-- 2. Obtener datos del catálogo de productos para el contenido
    SELECT upc, name_product INTO v_upc, v_description 
    FROM products 
    WHERE sku = p_sku;

    -- 3. Insertar en la tabla content (una fila por cada unidad para tu sistema de trazabilidad)
    -- Usamos un bucle para que cada pieza tenga su propio ID único con amount = 1
    WHILE p_cantidad > 0 DO
        INSERT INTO content (orden_surtido, id_order, product_sku, upc, description, amount)
        VALUES (p_orden_surtido, v_order_id, p_sku, v_upc, v_description, 1);
        SET p_cantidad = p_cantidad - 1;
    END WHILE;

END