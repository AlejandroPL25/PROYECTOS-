CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_actualizar_series_code`(
    IN old_series VARCHAR(30),
    IN new_series VARCHAR(30)
)
BEGIN
    DECLARE filas_afectadas INT;

    -- Actualizar el series_code
    UPDATE registration
    SET series_code = new_series
    WHERE series_code = old_series;

    -- Obtener el número de filas afectadas
    SET filas_afectadas = ROW_COUNT();

    -- Opcional: mostrar un mensaje
    IF filas_afectadas > 0 THEN
        SELECT CONCAT('Se actualizaron ', filas_afectadas, ' registro(s).') AS mensaje;
    ELSE
        SELECT 'No se encontró ningún registro con ese series_code.' AS mensaje;
    END IF;
END