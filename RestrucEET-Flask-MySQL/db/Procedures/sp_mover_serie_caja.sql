-- Mueve una serie de una caja a otra y ajusta el contenido de ambas.
CREATE PROCEDURE `sp_mover_serie_caja`(IN p_order_id INT, IN p_series_code VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_upc VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_caja_origen INT, IN p_caja_destino INT)
BEGIN
    DECLARE v_content_destino INT;

    -- 1. La serie cambia de caja
    UPDATE registration
    SET id_pedido_caja = p_caja_destino
    WHERE series_code = p_series_code
      AND order_id = p_order_id;

    -- 2. Una pieza menos en la caja origen
    UPDATE content
    SET amount = amount - 1
    WHERE id_pedido_caja = p_caja_origen
      AND upc = p_upc
    LIMIT 1;

    -- 3. Una pieza más en la caja destino (si no tenía ese producto, se clona el renglón)
    SET v_content_destino = (SELECT id FROM content
                             WHERE id_pedido_caja = p_caja_destino AND upc = p_upc
                             LIMIT 1);

    IF v_content_destino IS NOT NULL THEN
        UPDATE content
        SET amount = amount + 1
        WHERE id = v_content_destino;
    ELSE
        INSERT INTO content (orden_surtido, id_order, product_sku, upc, description,
                             amount, id_pedido_caja, id_caja_master)
        SELECT orden_surtido, p_order_id, product_sku, upc, description,
               1, p_caja_destino, id_caja_master
        FROM content
        WHERE id_pedido_caja = p_caja_origen
          AND upc = p_upc
        LIMIT 1;
    END IF;
END