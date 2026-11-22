CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_todas_cajas_pedido`(IN p_order_id INT)
BEGIN
    SELECT 
        id, 
        numero_caja, 
        es_pallet
    FROM pedido_cajas_surtido 
    WHERE id_order = p_order_id 
      AND estado != 'VALIDADA'; 
END