CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_insertar_incidencia`(
    IN p_order_id INT,
    IN p_tipo VARCHAR(50),
    IN p_id_operador INT,
    IN p_area VARCHAR(50), -- NUEVO PARÁMETRO
    IN p_descripcion TEXT
)
BEGIN
    INSERT INTO order_incidencias (order_id, tipo, id_operador, area_responsable, descripcion)
    VALUES (p_order_id, p_tipo, p_id_operador, p_area, p_descripcion);
END