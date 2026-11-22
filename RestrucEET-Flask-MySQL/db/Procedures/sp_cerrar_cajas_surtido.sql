CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_cerrar_cajas_surtido`(IN p_order_id INT)
BEGIN
    UPDATE pedido_cajas_surtido
    SET estado = 'CERRADA',
        closed_at = NOW()
    WHERE id_order = p_order_id
      AND estado = 'ABIERTA';
END