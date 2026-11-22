CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_admin_ver_contenido_pedido`(IN p_id INT)
BEGIN
    SELECT
        c.id_caja_master,
        c.product_sku,
        c.description,
        c.amount,
        pcs.numero_caja,  
        pcs.es_pallet     
    FROM content c
    LEFT JOIN pedido_cajas_surtido pcs ON c.id_pedido_caja = pcs.id
    WHERE c.id_order = p_id;
END