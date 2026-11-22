CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_productos_para_cubicaje`(IN p_order_id INT)
BEGIN
    SELECT c.id, c.amount, p.upc, p.name_product, p.sku, p.peso_producto,
           (CAST(p.medida_largo_producto AS DECIMAL(10,2)) * CAST(p.medida_ancho_producto AS DECIMAL(10,2)) * CAST(p.medida_alto_producto AS DECIMAL(10,2))) as vol_unitario,
           p.medida_largo_producto, p.medida_ancho_producto, p.medida_alto_producto
    FROM content c
    JOIN products p ON c.upc = p.upc
    WHERE c.id_order = p_order_id
    ORDER BY vol_unitario DESC;
END