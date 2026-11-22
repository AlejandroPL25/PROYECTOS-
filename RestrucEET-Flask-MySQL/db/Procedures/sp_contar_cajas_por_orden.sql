CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_contar_cajas_por_orden`(IN p_order_id INT)
BEGIN
    SELECT COUNT(*) as total FROM pedido_cajas_surtido WHERE id_order = p_order_id;
END