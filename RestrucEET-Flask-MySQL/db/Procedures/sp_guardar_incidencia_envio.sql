-- Crea o actualiza la incidencia de envío de una orden.
CREATE PROCEDURE `sp_guardar_incidencia_envio`(IN p_order_id INT, IN p_descripcion TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    -- Una incidencia por orden: si ya existe, se reemplaza la descripción.
    INSERT INTO envios_incidencias (order_id, descripcion)
    VALUES (p_order_id, p_descripcion)
    ON DUPLICATE KEY UPDATE descripcion = p_descripcion;
END