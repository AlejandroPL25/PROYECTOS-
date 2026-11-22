-- Suma puntos al operador; regresa cuántas filas se actualizaron.
CREATE PROCEDURE `sp_sumar_puntaje_operador`(IN p_operador_id INT, IN p_puntos INT)
BEGIN
    UPDATE operadores
    SET puntaje_total = COALESCE(puntaje_total, 0) + p_puntos
    WHERE id = p_operador_id;

    SELECT ROW_COUNT() AS filas_afectadas;
END