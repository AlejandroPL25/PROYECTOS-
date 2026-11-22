CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_validar_asignacion_chofer`(
    IN p_orden_surtido int,
    IN p_operador_id INT
)
BEGIN
    -- Validamos si existe el número de orden/factura asignado a este operador
    SELECT orden_surtido, operador_id
    FROM envios
    WHERE orden_surtido = p_orden_surtido
      AND operador_id = p_operador_id
    LIMIT 1;
END
