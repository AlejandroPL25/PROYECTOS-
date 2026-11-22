CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_modificar_status_pedido`(
    IN p_id INT,
    IN p_status_pos INT
)
BEGIN
    DECLARE v_status ENUM(
        'Pendiente',
        'En curso',
        'Surtido',
        'Surtido parcial',
        'Enviado',
        'Entregado',
        'Cancelado'
    );

    IF p_status_pos IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Se requiere el status';
    END IF;

    CASE p_status_pos
        WHEN 1 THEN SET v_status = 'Pendiente';
        WHEN 2 THEN SET v_status = 'En curso';
        WHEN 3 THEN SET v_status = 'Surtido';
        WHEN 4 THEN SET v_status = 'Surtido parcial';
        WHEN 5 THEN SET v_status = 'Enviado';
        WHEN 6 THEN SET v_status = 'Entregado';
        WHEN 7 THEN SET v_status = 'Cancelado';
        ELSE
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Status no válido';
    END CASE;

    UPDATE orders
    SET status = v_status
    WHERE id = p_id;

    SELECT CONCAT('El pedido fue actualizado a: ', v_status) AS mensaje;
END


# Se modifica el estatus de un pedido a traves de su id