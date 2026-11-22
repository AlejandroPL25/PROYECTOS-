-- Renglones de contenido (SKU, cantidad) de un pedido.
CREATE PROCEDURE `sp_listar_content_pedido`(IN p_order_id INT)
BEGIN
    SELECT product_sku, amount
    FROM content
    WHERE id_order = p_order_id;
END