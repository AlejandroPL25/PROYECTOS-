CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_llamar_registros_pdf`(IN p_order_id INT)
BEGIN
    IF p_order_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = "Se requiere un ID"; END IF;

    SELECT
        pcs.id_caja_master AS caja_id,        
        
        -- Contador separado para el reporte
        (SELECT COUNT(*) FROM pedido_cajas_surtido p2 
         WHERE p2.id_order = pcs.id_order 
           AND p2.es_pallet = pcs.es_pallet 
           AND p2.id <= pcs.id) AS numero_caja,       
           
        p.sku AS sku,                 
        p.name_product AS descripcion,       
        r.upc AS upc,                         
        COUNT(r.id) AS piezas               
    FROM pedido_cajas_surtido pcs
    INNER JOIN registration r ON r.id_pedido_caja = pcs.id
    INNER JOIN products p ON r.upc = p.upc
    WHERE pcs.id_order = p_order_id 
      AND r.status = 'Surtido'
      
    -- CORRECCIÓN: Agregamos pcs.id, pcs.id_order y pcs.es_pallet al GROUP BY
    -- para cumplir con las reglas estrictas de MySQL.
    GROUP BY 
        pcs.id, 
        pcs.id_caja_master, 
        pcs.id_order, 
        pcs.es_pallet, 
        p.sku, 
        p.name_product, 
        r.upc
        
    ORDER BY pcs.id_caja_master ASC, pcs.id ASC, p.sku ASC;
END