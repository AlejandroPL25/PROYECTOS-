-- Elimina una evidencia (opcionalmente solo si es del operador).
CREATE PROCEDURE `sp_eliminar_evidencia`(IN p_id INT, IN p_id_operador INT)
BEGIN
    -- p_id_operador: NULL para no restringir al dueño de la evidencia.
    DELETE FROM evidencias_pedido
    WHERE id = p_id
      AND (p_id_operador IS NULL OR id_operador = p_id_operador);
END