CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_puntaje_operadores`()
BEGIN
    SELECT nombre, apellido, puntaje_total
    FROM operadores
    WHERE area_asignada = "EMPAQUE" and puntaje_total > 0
    order by puntaje_total desc;
END