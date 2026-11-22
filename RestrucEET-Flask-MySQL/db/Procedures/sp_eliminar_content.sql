-- Elimina un renglón de contenido.
CREATE PROCEDURE `sp_eliminar_content`(IN p_content_id INT)
BEGIN
    DELETE FROM content
    WHERE id = p_content_id;
END