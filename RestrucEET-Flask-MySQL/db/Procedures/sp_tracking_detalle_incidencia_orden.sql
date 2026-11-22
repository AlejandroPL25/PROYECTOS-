-- Detalle de una incidencia de orden.
CREATE PROCEDURE `sp_tracking_detalle_incidencia_orden`(IN p_incidencia_id INT)
BEGIN
    SELECT oi.id, oi.order_id, oi.tipo, oi.area_responsable,
           oi.descripcion, oi.created_at,
           CONCAT_WS(' ', op.nombre, op.apellido) AS operador
    FROM order_incidencias oi
    LEFT JOIN operadores op ON op.id = oi.id_operador
    WHERE oi.id = p_incidencia_id;
END