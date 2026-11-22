-- Indica si un UPC pertenece a la caja (o al pedido, en modo libre).
CREATE PROCEDURE `sp_validar_UPC_en_caja`(IN p_id_pedido_caja INT, IN p_upc VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_modo_libre TINYINT(1);

    SELECT id_order, modo_libre INTO v_order_id, v_modo_libre
    FROM pedido_cajas_surtido
    WHERE id = p_id_pedido_caja;

    -- Mismo criterio que sp_validar_UPC_cantidad_en_caja:
    -- modo libre valida contra todo el pedido; modo sugerido, contra la caja
    -- (o sus cajas hijas, si es un pallet).
    IF v_modo_libre = 1 THEN
        SELECT EXISTS (SELECT 1 FROM content
                       WHERE id_order = v_order_id AND upc = p_upc) AS valido;
    ELSE
        SELECT EXISTS (SELECT 1
                       FROM content c
                       JOIN pedido_cajas_surtido pcs ON pcs.id = c.id_pedido_caja
                       WHERE c.upc = p_upc
                         AND (pcs.id = p_id_pedido_caja OR pcs.parent_bulto_id = p_id_pedido_caja)) AS valido;
    END IF;
END