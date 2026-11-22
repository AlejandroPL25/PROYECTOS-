CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_solicitar_reapertura`(
    IN p_order_id INT,
    IN p_operador_id INT,
    IN p_motivo TEXT
)
BEGIN
    DECLARE v_status_actual VARCHAR(50);
    SELECT status INTO v_status_actual FROM orders WHERE id = p_order_id;

    -- Usamos status_solicitado = 99 como código interno para "Reabrir Caja"
    INSERT INTO solicitudes_autorizacion (
        order_id, operador_id, status_anterior, status_solicitado, motivo, estado
    ) VALUES (
        p_order_id, p_operador_id, v_status_actual, 99, p_motivo, 'Pendiente'
    );
END
