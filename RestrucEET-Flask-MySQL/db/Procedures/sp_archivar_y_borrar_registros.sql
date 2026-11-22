CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_archivar_y_borrar_registros`(IN p_order_id INT)
BEGIN
    DECLARE v_lote_id VARCHAR(50);
    SET v_lote_id = UUID(); -- Generador del ID único para este borrado
    
    START TRANSACTION;

    -- A) COPIAR: Respaldamos los registros de series
    INSERT INTO registration_historico (
        id_original, order_id, id_pedido_caja, id_lote_borrado, upc, series_code, status, created_at
    )
    SELECT 
        id, order_id, id_pedido_caja, v_lote_id, upc, series_code, status, created_at
    FROM registration
    WHERE order_id = p_order_id;

    -- B) CORTAR SERIES: Liberamos los números de serie
    DELETE FROM registration 
    WHERE order_id = p_order_id;

    -- C) LIMPIAR HIJOS SIN CASCADE: Borramos las cajas surtidas asociadas a las cajas maestras
    DELETE pcs 
    FROM pedido_cajas_surtido pcs
    INNER JOIN master_boxes mb ON pcs.id_caja_master = mb.id
    WHERE mb.id_order = p_order_id;

    -- D) LIMPIAR CAJAS MAESTRAS
    DELETE FROM master_boxes 
    WHERE id_order = p_order_id;

    -- E) LIMPIAR PADRE: Borramos el pedido principal
    DELETE FROM orders 
    WHERE id = p_order_id;

    COMMIT;
END