CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_actualizar_catalogo_caja`(
    IN p_id_pedido_caja INT,
    IN p_id_catalogo_caja INT,
    IN p_es_pallet BOOLEAN
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_es_pallet_actual BOOLEAN;
    DECLARE v_parent_bulto_id INT;
    DECLARE v_nuevo_numero INT;

    -- 1. Revisar qué tipo de contenedor es actualmente, y si ya tiene padre
    SELECT id_order, es_pallet, parent_bulto_id 
      INTO v_order_id, v_es_pallet_actual, v_parent_bulto_id
    FROM pedido_cajas_surtido 
    WHERE id = p_id_pedido_caja;

    -- BLINDAJE: una unidad que ya es hija de un pallet JAMÁS puede
    -- convertirse en pallet. Evita el pallet-dentro-de-pallet.
    IF v_parent_bulto_id IS NOT NULL AND p_es_pallet = 1 THEN

        SELECT 'ERROR' AS resultado, 
               'Esta unidad ya pertenece a un pallet; no puede convertirse en otro pallet.' AS mensaje;

    ELSE
        -- 2. MAGIA: Solo recalcular el número si el operador cambió el tipo
        IF v_es_pallet_actual != p_es_pallet THEN

            SELECT IFNULL(MAX(numero_caja), 0) + 1 INTO v_nuevo_numero
            FROM pedido_cajas_surtido 
            WHERE id_order = v_order_id 
              AND es_pallet = p_es_pallet 
              AND id != p_id_pedido_caja;
              
            UPDATE pedido_cajas_surtido
            SET id_catalogo_caja = p_id_catalogo_caja,
                es_pallet = p_es_pallet,
                numero_caja = v_nuevo_numero
            WHERE id = p_id_pedido_caja;
            
        ELSE
            UPDATE pedido_cajas_surtido
            SET id_catalogo_caja = p_id_catalogo_caja,
                es_pallet = p_es_pallet
            WHERE id = p_id_pedido_caja;
        END IF;

        SELECT 'OK' AS resultado, NULL AS mensaje;
    END IF;
END