CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_info_packing_slip`(IN p_id_pedido_caja INT)
BEGIN
    SELECT 
        o.orden_surtido, 
        o.cliente, 
        o.direccion_envio, 
        o.warehouse, 
        o.grupo_almacen,
        
        --  NUMERO DE CAJA / PALLET (secuencial dentro de su grupo)
        (
            SELECT COUNT(*) 
            FROM pedido_cajas_surtido p2 
            WHERE p2.id_order = pcs.id_order 
              AND p2.es_pallet = pcs.es_pallet 
              AND (
                    -- mismo nivel (raíz)
                    (pcs.parent_bulto_id IS NULL AND p2.parent_bulto_id IS NULL)
                    -- o mismo pallet
                    OR (pcs.parent_bulto_id IS NOT NULL AND p2.parent_bulto_id = pcs.parent_bulto_id)
                  )
              AND p2.id <= pcs.id
        ) AS numero_caja,
           
        pcs.es_pallet, 
        pcs.modo_libre,
        
        CONCAT(op.nombre, ' ', op.apellido) AS nombre_operador,
        
        COALESCE(cc.nombre_caja, cp.nombre_pallet, 'Contenedor') AS nombre_caja,
        
        -- TOTAL CORRECTO (clave del fix)
        (
            SELECT COUNT(*) 
            FROM pedido_cajas_surtido p2
            WHERE p2.id_order = pcs.id_order
              AND p2.estado != 'CANCELADO'
              AND (
                    -- Caso 1: contenedor raíz (cajas o pallets independientes)
                    (pcs.parent_bulto_id IS NULL AND p2.parent_bulto_id IS NULL AND p2.es_pallet = pcs.es_pallet)
                    
                    OR
                    
                    -- Caso 2: cajas dentro del mismo pallet
                    (pcs.parent_bulto_id IS NOT NULL AND p2.parent_bulto_id = pcs.parent_bulto_id AND p2.es_pallet = 0)
                  )
        ) AS total_cajas

    FROM pedido_cajas_surtido pcs
    JOIN orders o ON pcs.id_order = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    LEFT JOIN catalogo_cajas cc 
        ON pcs.id_catalogo_caja = cc.id AND pcs.es_pallet = 0
    LEFT JOIN catalogo_pallets cp 
        ON pcs.id_catalogo_caja = cp.id AND pcs.es_pallet = 1
        
    WHERE pcs.id = p_id_pedido_caja;

END