CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_upc_pedido`(IN p_id_pedido_caja INT)
BEGIN

    SELECT
        c.upc,
        SUM(c.amount) AS cantidad_total,
        COALESCE(SUM(r.escaneados),0) AS escaneados,
        GREATEST(SUM(c.amount) - COALESCE(SUM(r.escaneados),0),0) AS faltantes

    FROM content c

    LEFT JOIN (
        SELECT
            upc,
            id_pedido_caja,
            COUNT(*) escaneados
        FROM registration
        WHERE status = 'Surtido'
        GROUP BY upc, id_pedido_caja
    ) r 
        ON r.upc = c.upc
        AND r.id_pedido_caja = c.id_pedido_caja

    WHERE EXISTS (
        SELECT 1
        FROM pedido_cajas_surtido pcs
        WHERE pcs.id = c.id_pedido_caja
        AND (
            pcs.id = p_id_pedido_caja
            OR pcs.parent_bulto_id = p_id_pedido_caja
        )
    )

    GROUP BY c.upc
    HAVING faltantes > 0
    ORDER BY c.upc;

END