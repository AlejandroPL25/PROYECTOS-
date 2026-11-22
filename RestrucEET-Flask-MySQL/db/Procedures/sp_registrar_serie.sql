CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_registrar_serie`(
    IN p_order_id INT,
    IN p_id_pedido_caja INT,
    IN p_series_code VARCHAR(100),
    IN p_upc VARCHAR(20),
    IN p_status_pos INT
)
BEGIN
    DECLARE v_status ENUM('Surtido', 'No surtido');
    CASE p_status_pos
        WHEN 1 THEN SET v_status = 'Surtido';
        WHEN 2 THEN SET v_status = 'No surtido';
        ELSE SET v_status = 'Surtido';
    END CASE;
    
    INSERT INTO registration (order_id, id_pedido_caja, upc, series_code, `status`) 
    VALUES (p_order_id, p_id_pedido_caja, p_upc, p_series_code, v_status);
END