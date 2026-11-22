-- Cajas con producto que aún no pasan la validación de peso.
CREATE PROCEDURE `sp_contar_cajas_no_validadas`(IN p_order_id INT)
BEGIN
    SELECT COUNT(*) AS no_validadas
    FROM pedido_cajas_surtido pcs
    WHERE pcs.id_order = p_order_id
      AND pcs.estado <> 'VALIDADA'
      AND EXISTS (SELECT 1 FROM registration r WHERE r.id_pedido_caja = pcs.id);
END