-- Limpia renglones de contenido que quedaron en cero.
CREATE PROCEDURE `sp_eliminar_content_vacio`(IN p_order_id INT)
BEGIN
    DELETE FROM content
    WHERE id_order = p_order_id
      AND amount <= 0;
END