CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_operador_por_id`(IN p_id INT)
BEGIN
    SELECT id, nombre, apellido, correo
    FROM operadores
    WHERE id = p_id;
END