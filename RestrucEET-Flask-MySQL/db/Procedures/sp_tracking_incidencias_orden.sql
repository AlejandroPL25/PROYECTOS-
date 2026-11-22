-- Incidencias registradas a nivel orden.
CREATE PROCEDURE `sp_tracking_incidencias_orden`(IN p_order_id INT)
BEGIN
    SELECT id, tipo, area_responsable, descripcion, created_at
    FROM order_incidencias
    WHERE order_id = p_order_id
    ORDER BY created_at;
END