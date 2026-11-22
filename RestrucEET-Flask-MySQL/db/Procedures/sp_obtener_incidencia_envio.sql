-- Incidencia de envío de un pedido (máx. una por orden).
CREATE PROCEDURE `sp_obtener_incidencia_envio`(IN p_order_id INT)
BEGIN
    SELECT order_id, descripcion, created_at, ruta_archivo
    FROM envios_incidencias
    WHERE order_id = p_order_id;
END