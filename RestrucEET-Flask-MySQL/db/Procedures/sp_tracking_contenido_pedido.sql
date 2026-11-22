-- Contenido agrupado por SKU/UPC de un pedido.
CREATE PROCEDURE `sp_tracking_contenido_pedido`(IN p_order_id INT)
BEGIN
    SELECT product_sku, upc, description, SUM(amount) AS cantidad
    FROM content
    WHERE id_order = p_order_id
    GROUP BY product_sku, upc, description;
END