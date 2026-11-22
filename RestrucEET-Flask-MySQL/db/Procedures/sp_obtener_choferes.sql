CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_choferes`()
BEGIN
    SELECT id, nombre, apellido 
    FROM operadores 
    WHERE tipo_empleado = 'chofer';
END