-- Ajusta a la baja la cantidad de un renglón de contenido.
CREATE PROCEDURE `sp_ajustar_cantidad_content`(IN p_content_id INT, IN p_cantidad INT)
BEGIN
    -- Solo permite bajar la cantidad (auditoría): nunca la aumenta.
    UPDATE content
    SET amount = LEAST(p_cantidad, amount)
    WHERE id = p_content_id;
END