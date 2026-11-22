CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_finalizar_pedido_y_solicitud`(
    IN p_order_id INT,
    IN p_operador_id INT,
    IN p_motivo TEXT
)
BEGIN
    DECLARE v_status_actual VARCHAR(50);
    DECLARE v_status_solicitado INT;

    -- Manejar valor por defecto del motivo
    IF p_motivo IS NULL OR p_motivo = '' THEN
        SET p_motivo = 'Para surtir';
    END IF;

    -- Status solicitado como entero (Surtido = 2, ajustar según tu lógica)
    SET v_status_solicitado = 2;

    -- Obtener status actual
    SELECT status
    INTO v_status_actual
    FROM orders
    WHERE id = p_order_id
    FOR UPDATE;

    IF v_status_actual IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pedido no existe';
    END IF;

    -- Cambiar status del pedido
    CALL sp_finalizar_pedido(p_order_id, p_operador_id);

    -- Crear solicitud de autorización
    INSERT INTO solicitudes_autorizacion (
        order_id,
        operador_id,
        status_anterior,
        status_solicitado,
        motivo
    ) VALUES (
        p_order_id,
        p_operador_id,
        v_status_actual,
        v_status_solicitado,
        p_motivo
    );
END