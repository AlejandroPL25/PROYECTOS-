DELIMITER //

CREATE EVENT ev_cierre_y_reset_periodo
ON SCHEDULE EVERY 1 MONTH
STARTS '2026-07-30 23:59:59' -- Próxima ejecución (se calcula según tu fecha actual)
DO
BEGIN
    -- Resetear el puntaje total de los operadores a 0.
    -- Así, el día 15 por la mañana el conteo inicia limpio.
    UPDATE operadores
    SET puntaje_total = 0
    WHERE activo = 1;

END //

DELIMITER ;