-- Evidencias de un pedido con filtros opcionales. Genérico.
CREATE PROCEDURE `sp_listar_evidencias_pedido`(IN p_order_id INT, IN p_tipos VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_id_operador INT)
BEGIN
    -- p_tipos: lista separada por comas (ej. 'ANTES_PESO,DESPUES_PESO') o NULL para todas.
    -- p_id_operador: NULL para no filtrar por operador.
    SELECT id, order_id, ruta_archivo, tipo, fecha, id_operador
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND (p_tipos IS NULL OR p_tipos = '' OR FIND_IN_SET(UPPER(tipo), UPPER(p_tipos)) > 0)
      AND (p_id_operador IS NULL OR id_operador = p_id_operador)
    ORDER BY id ASC;
END