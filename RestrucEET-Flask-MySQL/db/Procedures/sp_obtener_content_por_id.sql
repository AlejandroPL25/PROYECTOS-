-- Un renglón de contenido por id.
CREATE PROCEDURE `sp_obtener_content_por_id`(IN p_content_id INT)
BEGIN
    SELECT id, product_sku, description, amount
    FROM content
    WHERE id = p_content_id;
END