-- Cajas cerradas/validadas de un pedido con piezas reales.
CREATE PROCEDURE `sp_listar_cajas_cerradas_pedido`(IN p_order_id INT)
BEGIN
    SELECT pcs.id,
           pcs.numero_caja,
           pcs.es_pallet,
           (SELECT COUNT(*) FROM registration r
             WHERE r.id_pedido_caja = pcs.id AND r.status = 'Surtido') AS cantidad_actual
    FROM pedido_cajas_surtido pcs
    WHERE pcs.id_order = p_order_id
      AND pcs.estado IN ('CERRADA', 'VALIDADA');
END