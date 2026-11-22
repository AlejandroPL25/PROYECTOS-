CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_llamar_registros_pdf_caja_individual`(IN p_id_pedido_caja INT)
BEGIN
    SELECT p.sku AS sku, p.name_product AS descripcion, r.upc AS upc, COUNT(r.id) AS piezas
    FROM registration r
    INNER JOIN products p ON r.upc = p.upc
    WHERE r.id_pedido_caja = p_id_pedido_caja AND r.status = 'Surtido'
    GROUP BY p.sku, p.name_product, r.upc
        
    UNION ALL
    
    SELECT 
        -- Contador separado para el PDF interior
        CONCAT('CAJA-', 
            (SELECT COUNT(*) FROM pedido_cajas_surtido p2 
             WHERE p2.id_order = pcs.id_order 
               AND p2.es_pallet = pcs.es_pallet 
               AND p2.id <= pcs.id)
        ) AS sku,
        CONCAT('Sub-Caja Interna (Contiene ', pcs.total_esperado, ' piezas)') AS descripcion,
        'N/A' AS upc, 1 AS piezas
    FROM pedido_cajas_surtido pcs
    WHERE pcs.parent_bulto_id = p_id_pedido_caja AND pcs.estado = 'CERRADA'
    ORDER BY sku;
END