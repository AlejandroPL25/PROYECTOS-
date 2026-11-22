CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_registros_por_caja_pdf`(
    IN p_id_pedido_caja INT
)
BEGIN
    DECLARE v_es_pallet INT;
    DECLARE v_modo_libre INT;
    DECLARE v_order_id INT;

    -- 1. Descubrimos el tipo de contenedor, su modo y a que pedido pertenece
    SELECT es_pallet, modo_libre, id_order
    INTO v_es_pallet, v_modo_libre, v_order_id
    FROM pedido_cajas_surtido
    WHERE id = p_id_pedido_caja;

    -- REGLA 1 (Idea 2): Si es un PALLET y viene del MODO SUGERIDO (Padre e hijo)
    IF v_es_pallet = 1 AND v_modo_libre = 0 THEN
        -- En lugar de articulos, listamos las CAJAS (LPNs) que van en su interior
        SELECT
            CONCAT('LPN-', numero_caja) AS sku,
            'Caja Consolidada' AS descripcion,
            1 AS piezas
        FROM pedido_cajas_surtido
        WHERE id_order = v_order_id AND es_pallet = 0 AND estado != 'CANCELADO';

    -- REGLA 2: Si es CAJA normal, o un PALLET del MODO LIBRE (caja gigante)
    ELSE
        -- CORRECCION: Cruzamos registration con products usando el UPC real
        SELECT
            p.sku AS sku,
            p.name_product AS descripcion,
            COUNT(r.id) AS piezas
        FROM registration r
        INNER JOIN products p ON r.upc = p.upc
        WHERE r.id_pedido_caja = p_id_pedido_caja
          AND r.status = 'Surtido'
        GROUP BY p.sku, p.name_product
        ORDER BY p.sku;
    END IF;

END
