CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_comparar_pedido_auditoria`(IN p_id_auditoria INT)
BEGIN
    SELECT 
        ch.product_sku,
        ch.description,
        ch.amount_original AS cantidad_antes,
        IFNULL(c.amount, 0) AS cantidad_despues,
        (ch.amount_original - IFNULL(c.amount, 0)) AS diferencia
    FROM content_historico ch
    -- Usamos LEFT JOIN porque si el producto fue borrado por completo y su cantidad llegó a 0, 
    -- tu sistema actual lo elimina de la tabla 'content'. 
    -- El LEFT JOIN asegura que aún así podamos ver que antes existía.
    LEFT JOIN content c ON ch.id_order = c.id_order AND ch.product_sku = c.product_sku
    WHERE ch.id_auditoria = p_id_auditoria;
END