CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_finalizar_pedido`(IN p_id INT, IN p_operador_id INT)
BEGIN
	IF p_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = "Falta el ID del pedido";
    END IF;

    UPDATE orders 
    SET finished_at = CURRENT_TIMESTAMP, 
        `status` = "Surtido",
        id_operador = p_operador_id -- Necesitarías esta columna en tu tabla
    WHERE id = p_id;
END
# Se finaliza cambiando el estado del pedido por un "Entregado" por medio del ID del pedido