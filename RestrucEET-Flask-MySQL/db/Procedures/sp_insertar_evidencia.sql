CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_insertar_evidencia`(
    IN p_order_id INT,
    IN p_ruta_archivo VARCHAR(255),
    IN p_tipo VARCHAR(20),
    IN p_id_operador INT -- Nuevo parámetro
)
BEGIN
    INSERT INTO evidencias_pedido (order_id, ruta_archivo, tipo, id_operador)
    VALUES (p_order_id, p_ruta_archivo, p_tipo, p_id_operador);
END