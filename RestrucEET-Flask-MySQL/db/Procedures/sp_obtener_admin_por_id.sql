CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_admin_por_id`(IN p_id INT)
BEGIN
    SELECT id, nombre, apellido, correo ,rol
    FROM administradores
    WHERE id = p_id;
END