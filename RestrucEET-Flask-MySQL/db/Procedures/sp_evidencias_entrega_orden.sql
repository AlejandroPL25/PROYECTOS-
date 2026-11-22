-- Evidencias de entrega (excluye fotos de incidencia).
CREATE PROCEDURE `sp_evidencias_entrega_orden`(IN p_order_id INT)
BEGIN
    SELECT tipo, ruta_archivo, DATE_FORMAT(fecha, '%d/%m/%Y %h:%i %p') AS fecha
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND UPPER(tipo) NOT LIKE '%INCIDENCIA%'
    ORDER BY fecha DESC;
END