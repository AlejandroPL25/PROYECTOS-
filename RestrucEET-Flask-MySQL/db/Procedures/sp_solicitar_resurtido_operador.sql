CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_solicitar_resurtido_operador`(
    IN p_order_id INT,
    IN p_operador_id INT,
    IN p_motivo TEXT
)
BEGIN
    -- 1. Limpiamos cualquier autorización previa para ocultar botones
    DELETE FROM autorizaciones_resurtido WHERE order_id = p_order_id;

    -- 2. Aseguramos que el pedido se quede como Surtido Parcial
    UPDATE orders SET status = 'Surtido Parcial' WHERE id = p_order_id; 

    -- 3. Insertamos con el valor ENTERO 2 en status_solicitado
    INSERT INTO solicitudes_autorizacion (
        order_id,
        operador_id,
        status_anterior,
        status_solicitado, -- Esta columna es INT
        motivo,
        estado
    ) VALUES (
        p_order_id,
        p_operador_id,
        'Surtido Parcial',
        2, -- <--- Cambiado de 'Resurtido' a 2 (valor entero)
        p_motivo,
        'Pendiente'
    );
END