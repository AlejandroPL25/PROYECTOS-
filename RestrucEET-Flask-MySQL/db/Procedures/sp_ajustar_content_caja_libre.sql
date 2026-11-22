CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_ajustar_content_caja_libre`(
    IN p_id_caja_anterior INT,
    IN p_id_caja_nueva INT
)
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE v_id_content INT;
    DECLARE v_upc VARCHAR(50);
    DECLARE v_amount_planeado INT;
    DECLARE v_amount_escaneado INT;
    DECLARE v_diferencia INT;
    
    -- Cursor para recorrer todos los productos planeados en la caja anterior
    DECLARE cur CURSOR FOR 
        SELECT id, upc, amount 
        FROM content 
        WHERE id_pedido_caja = p_id_caja_anterior;
        
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;
    
    OPEN cur;
    
    read_loop: LOOP
        FETCH cur INTO v_id_content, v_upc, v_amount_planeado;
        IF done THEN
            LEAVE read_loop;
        END IF;
        
        -- Verificamos en la tabla registration cuántos se escanearon realmente en esa caja
        SELECT COUNT(*) INTO v_amount_escaneado 
        FROM registration 
        WHERE id_pedido_caja = p_id_caja_anterior AND upc = v_upc AND status = 'Surtido';
        
        -- Calcular cuántas piezas faltaron por meter de este UPC
        SET v_diferencia = v_amount_planeado - v_amount_escaneado;
        
        -- Si sobraron piezas, dejamos lo escaneado en la caja vieja y pasamos el resto a la nueva
        IF v_diferencia > 0 THEN
            -- 1. Actualizar la caja vieja con lo que REALMENTE se empacó
            UPDATE content 
            SET amount = v_amount_escaneado 
            WHERE id = v_id_content;
            
            -- 2. CORRECCIÓN: Crear las filas para la CAJA NUEVA usando product_sku y description
            INSERT INTO content (id_order, orden_surtido, id_caja_master, id_pedido_caja, product_sku, upc, description, amount)
            SELECT id_order, orden_surtido, id_caja_master, p_id_caja_nueva, product_sku, upc, description, v_diferencia
            FROM content
            WHERE id = v_id_content;
        END IF;
    END LOOP;
    
    CLOSE cur;
    
    -- Limpieza: Si no empacaste NINGUNA pieza de un UPC en la caja anterior, eliminamos el registro para evitar filas con amount = 0
    DELETE FROM content WHERE id_pedido_caja = p_id_caja_anterior AND amount = 0;
    
END