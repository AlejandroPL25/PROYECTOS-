CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_historial_puntos`()
BEGIN
    SELECT 
        o.nombre,
        o.apellido,
        hp.periodo_inicio,
        hp.periodo_fin,
        hp.puntaje_periodo,
        hp.puntaje_acumulado
    FROM historial_puntos hp
    INNER JOIN operadores o ON hp.id_operador = o.id
    ORDER BY hp.fecha_registro DESC; -- Trae los registros más recientes primero
END