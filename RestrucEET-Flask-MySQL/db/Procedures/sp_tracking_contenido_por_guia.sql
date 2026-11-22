-- Cajas y productos vinculados a una guía.
CREATE PROCEDURE `sp_tracking_contenido_por_guia`(IN p_guia VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT
        pcs.id AS id_pedido_caja,
        pcs.numero_caja,
        pcs.es_pallet,
        c.product_sku,
        c.description,
        SUM(c.amount) AS cantidad
    FROM pedido_cajas_surtido pcs
    JOIN content c ON c.id_pedido_caja = pcs.id
    WHERE pcs.guia_asignada = p_guia COLLATE utf8mb4_general_ci
    GROUP BY pcs.id, pcs.numero_caja, pcs.es_pallet, c.product_sku, c.description
    ORDER BY pcs.numero_caja, c.product_sku;
END