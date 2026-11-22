CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_detalle_pedido_ecommerce`(p_referencia VARCHAR(50))
BEGIN
    DECLARE p_order_id INT;

    -- Sintaxis correcta de MySQL: SELECT ... INTO variable
    SELECT id INTO p_order_id
    FROM orders
    WHERE referencia = p_referencia
    LIMIT 1;

    -- Datos generales del pedido
   SELECT 
    o.id,
    o.cliente,
    o.referencia,
    o.fecha_pedido,
    o.fecha_entrega,
    o.direccion_envio,
    o.factura,
    o.id_operador,
    CONCAT(op.nombre, ' ', op.apellido) AS operador
FROM orders o
LEFT JOIN operadores op 
    ON o.id_operador = op.id
WHERE o.id = p_order_id;

    -- Contenido del pedido
    SELECT 
   
    orden_surtido,
    product_sku,
    upc,
    description,
    amount
	FROM content
    WHERE id_order = p_order_id;

    -- Evidencias del pedido
    SELECT *
    FROM evidencias_pedido
    WHERE order_id = p_order_id;
END