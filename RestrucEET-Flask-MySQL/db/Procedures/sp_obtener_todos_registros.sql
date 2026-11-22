CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_todos_registros`(in p_order_id int)
BEGIN
	SELECT 
        r.upc, 
        p.name_product, -- Nombre del producto
        p.sku,
        r.series_code, 
        r.created_at, 
        r.`status`,
        pcs.numero_caja,
        pcs.es_pallet
    FROM registration r
    LEFT JOIN pedido_cajas_surtido pcs 
        ON r.id_pedido_caja = pcs.id
    LEFT JOIN products p 
        ON r.upc = p.upc -- Relación con products
    WHERE r.order_id = p_order_id
    ORDER BY r.created_at DESC;
END
# Nos da todos los registros que tiene una orden ordenados por la fecha de creación