-- Cajas/pallets de un pedido con su contenido.
CREATE PROCEDURE `sp_tracking_cajas_pedido`(IN p_order_id INT)
BEGIN
    SELECT
        pcs.id AS id_pedido_caja,
        pcs.numero_caja,
        pcs.es_pallet,
        pcs.parent_bulto_id,
        pcs.guia_asignada,
        cc.nombre_caja,
        cc.tipo_contenedor,
        cp.nombre_pallet,
        c.product_sku,
        c.description,
        SUM(c.amount) AS cantidad
    FROM content c
    JOIN pedido_cajas_surtido pcs ON c.id_pedido_caja = pcs.id
    LEFT JOIN catalogo_cajas cc
           ON COALESCE(pcs.id_catalogo_seleccionado, pcs.id_catalogo_caja) = cc.id AND pcs.es_pallet = 0
    LEFT JOIN catalogo_pallets cp
           ON COALESCE(pcs.id_catalogo_seleccionado, pcs.id_catalogo_caja) = cp.id AND pcs.es_pallet = 1
    WHERE c.id_order = p_order_id
    GROUP BY pcs.id, pcs.numero_caja, pcs.es_pallet, pcs.parent_bulto_id, pcs.guia_asignada,
             cc.nombre_caja, cc.tipo_contenedor, cp.nombre_pallet,
             c.product_sku, c.description
    ORDER BY pcs.numero_caja ASC;
END