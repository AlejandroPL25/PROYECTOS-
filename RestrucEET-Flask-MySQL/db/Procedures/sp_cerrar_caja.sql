CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_cerrar_caja`(
	IN p_id_pedido_caja INT,    
    IN p_id_catalogo_caja INT
)
BEGIN
    DECLARE v_id_master INT;
    DECLARE v_es_pallet BOOLEAN;

    -- 1. Identificar si lo que estamos cerrando es un Pallet o una Caja
    SELECT es_pallet, id_caja_master 
    INTO v_es_pallet, v_id_master 
    FROM pedido_cajas_surtido 
    WHERE id = p_id_pedido_caja;

    -- 2. Marcamos la unidad como CERRADA
    UPDATE pedido_cajas_surtido 
    SET estado = 'CERRADA', closed_at = NOW() 
    WHERE id = p_id_pedido_caja;

    -- 3. Lógica de actualización de plantillas y stock
    IF v_es_pallet THEN
        -- Si es PALLET:
        -- Solo descontamos stock del catálogo de pallets
        UPDATE catalogo_pallets 
        SET stock_disponible = stock_disponible - 1 
        WHERE id = p_id_catalogo_caja;
        
        -- Nota: No actualizamos master_boxes porque un pallet no es una "plantilla" de SKU
    ELSE
        -- Si es CAJA:
        -- Actualizamos la plantilla (master_boxes) para que el sistema "aprenda" 
        -- qué caja le queda mejor a estos productos en el futuro.
        IF p_id_catalogo_caja IS NOT NULL THEN
            UPDATE master_boxes 
            SET id_catalogo_caja = p_id_catalogo_caja 
            WHERE id = v_id_master;
            
            -- Descontamos stock del catálogo de cajas
            UPDATE catalogo_cajas 
            SET stock_disponible = stock_disponible - 1 
            WHERE id = p_id_catalogo_caja;
        END IF;
    END IF;
END