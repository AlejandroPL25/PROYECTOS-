CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_caja_detalle_completo`(
    IN p_id_pedido_caja INT
)
BEGIN
    SELECT 
        pcs.*, 
        -- Si id_catalogo_caja está en cajas, trae ese nombre; si no, el del pallet
        COALESCE(cc.nombre_caja, cp.nombre_pallet) AS nombre_caja,
        COALESCE(cc.alto, cp.alto_maximo) AS alto,
        COALESCE(cc.ancho, cp.ancho) AS ancho,
        COALESCE(cc.largo, cp.largo) AS largo,
        COALESCE(cc.peso_vacia, cp.peso_vacio) AS peso_vacia,
        'MIXTO' AS sku_referencia 
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_catalogo_caja = cc.id AND pcs.es_pallet = 0
    LEFT JOIN catalogo_pallets cp ON pcs.id_catalogo_caja = cp.id AND pcs.es_pallet = 1
    WHERE pcs.id = p_id_pedido_caja;
END