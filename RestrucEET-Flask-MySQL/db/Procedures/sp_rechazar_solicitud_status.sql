CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_rechazar_solicitud_status`(
    IN p_solicitud_id INT,
    IN p_admin_id INT
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_status_anterior ENUM(
        'Pendiente',
        'En curso',
        'Surtido',
        'Surtido parcial',
        'Enviado',
        'Entregado',
        'Cancelado'
    );
    DECLARE v_status_pos INT;

    SELECT sa.order_id, sa.status_anterior
    INTO v_order_id, v_status_anterior
    FROM solicitudes_autorizacion sa
    WHERE sa.id = p_solicitud_id
      AND sa.estado = 'Pendiente';

    IF v_order_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Solicitud no válida';
    END IF;

    -- Convertir ENUM a status_pos
    SET v_status_pos =
        CASE v_status_anterior
            WHEN 'Pendiente' THEN 1
            WHEN 'En curso' THEN 2
            WHEN 'Surtido' THEN 3
            WHEN 'Surtido parcial' THEN 4
            WHEN 'Enviado' THEN 5
            WHEN 'Entregado' THEN 6
            WHEN 'Cancelado' THEN 7
        END;

    -- Revertir usando TU SP
    CALL sp_modificar_status_pedido(v_order_id, v_status_pos);

    UPDATE solicitudes_autorizacion
    SET estado = 'Rechazado',
        fecha_autorizacion = NOW(),
        autorizado_por = p_admin_id
    WHERE id = p_solicitud_id;
END