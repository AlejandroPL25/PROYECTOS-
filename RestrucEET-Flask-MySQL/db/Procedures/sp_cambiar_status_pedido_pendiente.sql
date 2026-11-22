CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_cambiar_status_pedido_pendiente`(
    IN p_order_id INT,
    IN p_operador_id INT,
    IN p_status_pos INT,
    IN p_motivo TEXT
)
BEGIN
    DECLARE v_status_actual ENUM(
        'Pendiente',
        'En curso',
        'Surtido',
        'Surtido parcial',
        'Enviado',
        'Entregado',
        'Cancelado'
    );

    -- 1️⃣ Obtener status actual
    SELECT status
    INTO v_status_actual
    FROM orders
    WHERE id = p_order_id
    FOR UPDATE;

    IF v_status_actual IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Pedido no existe';
    END IF;

    -- 2️⃣ Cambiar status usando TU SP
    CALL sp_modificar_status_pedido(p_order_id, p_status_pos);

    -- 3️⃣ Crear solicitud de autorización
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
        p_status_pos,
        p_motivo
    );
END