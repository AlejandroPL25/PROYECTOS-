CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_asignar_paqueteria`(
    IN p_orden_surtido INT,
    IN p_paqueteria VARCHAR(50),
    IN p_operador_id INT,
    IN p_unidad_transporte VARCHAR(100),
    IN p_auxiliar1_id INT,
    IN p_auxiliar2_id INT,
    IN p_auxiliar3_id INT,
    IN p_guia VARCHAR(50),
    IN p_asignado_por INT 
)
BEGIN
    -- Insertamos el nuevo registro incluyendo el ID de quien asigna
    INSERT INTO envios (
        orden_surtido, paqueteria, operador_id, unidad_transporte, 
        guia, auxiliar1_id, auxiliar2_id, auxiliar3_id, asignado_por
    )
    VALUES (
        p_orden_surtido, p_paqueteria, p_operador_id, p_unidad_transporte, 
        p_guia, p_auxiliar1_id, p_auxiliar2_id, p_auxiliar3_id, p_asignado_por
    );

    -- Cambiamos automáticamente el status de la orden a 'Enviado'
    UPDATE orders 
    SET status = 'Enviado' 
    WHERE orden_surtido = p_orden_surtido 
      AND status = 'Surtido';
END