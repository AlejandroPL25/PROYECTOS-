-- Datos de envío (paquetería/chofer) de una orden.
CREATE PROCEDURE `sp_tracking_envio_orden`(IN p_orden_surtido INT)
BEGIN
    SELECT e.paqueteria, e.guia, e.unidad_transporte,
           CONCAT_WS(' ', op.nombre, op.apellido) AS chofer
    FROM envios e
    LEFT JOIN operadores op ON op.id = e.operador_id
    WHERE e.orden_surtido = p_orden_surtido;
END