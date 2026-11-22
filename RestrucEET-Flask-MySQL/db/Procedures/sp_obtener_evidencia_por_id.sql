-- Una evidencia por id, opcionalmente validando que pertenezca al operador.
CREATE PROCEDURE `sp_obtener_evidencia_por_id`(IN p_id INT, IN p_id_operador INT)
BEGIN
    -- p_id_operador: NULL para no restringir al dueño de la evidencia.
    SELECT id, order_id, ruta_archivo, tipo, fecha, id_operador
    FROM evidencias_pedido
    WHERE id = p_id
      AND (p_id_operador IS NULL OR id_operador = p_id_operador);
END