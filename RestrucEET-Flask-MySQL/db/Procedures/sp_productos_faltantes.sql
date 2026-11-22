CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_productos_faltantes`(IN p_id_pedido_caja INT)
BEGIN
    IF EXISTS (SELECT id FROM pedido_cajas_surtido WHERE id = p_id_pedido_caja) THEN
        SELECT 
            pcs.id AS id_caja,
            -- CAMBIO: Usamos total_esperado de la tabla pcs en lugar de mb.pieces_per_box
            pcs.total_esperado, 
            COUNT(r.id) AS registros_escaneados,
            (pcs.total_esperado - COUNT(r.id)) AS faltantes
        FROM pedido_cajas_surtido pcs
        LEFT JOIN registration r ON r.id_pedido_caja = pcs.id 
        WHERE pcs.id = p_id_pedido_caja
        GROUP BY pcs.id, pcs.total_esperado; 
    ELSE
        SELECT "No existe la caja de pedido proporcionada" AS mensaje;
    END IF;
END