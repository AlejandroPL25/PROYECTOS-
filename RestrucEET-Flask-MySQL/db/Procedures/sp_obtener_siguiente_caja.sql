CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_siguiente_caja`(IN p_order_id INT)
BEGIN
    SELECT 
        pcs.id, pcs.id_order, pcs.orden_surtido, pcs.id_caja_master, pcs.id_catalogo_caja,
        pcs.total_esperado, pcs.peso_esperado, pcs.estado, pcs.es_pallet, pcs.modo_libre, pcs.parent_bulto_id,

        -- Contador separado para la pantalla
        (SELECT COUNT(*) FROM pedido_cajas_surtido p2 
         WHERE p2.id_order = pcs.id_order 
           AND p2.es_pallet = pcs.es_pallet 
           AND p2.id <= pcs.id) AS numero_caja,
        
        COALESCE(cc.nombre_caja, cp.nombre_pallet) AS nombre_caja,
        COALESCE(cc.largo, cp.largo) AS largo, 
        COALESCE(cc.ancho, cp.ancho) AS ancho, 
        COALESCE(cc.alto, cp.alto_maximo) AS alto, 
        COALESCE(cc.peso_vacia, cp.peso_vacio) AS peso_vacia
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_catalogo_caja = cc.id AND pcs.es_pallet = 0
    LEFT JOIN catalogo_pallets cp ON pcs.id_catalogo_caja = cp.id AND pcs.es_pallet = 1
    WHERE pcs.id_order = p_order_id 
      AND pcs.estado = 'ABIERTA' 
      AND (SELECT COUNT(*) FROM registration WHERE id_pedido_caja = pcs.id) < pcs.total_esperado
    ORDER BY (pcs.parent_bulto_id IS NOT NULL) DESC, pcs.id ASC
    LIMIT 1;
END