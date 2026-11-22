CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_admin_mapear_id`()
BEGIN
	SELECT id, nombre, apellido FROM administradores;
END