CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_admin_ver_pedidos_resumen`(
    IN p_limit INT,
    IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT
        o.id,
        o.orden_surtido,
        o.cliente,
        o.referencia,
        o.status,
        o.fecha_pedido,
        o.finished_at as final_surtido,
        o.started_at AS inicio_surtido
    FROM orders o
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    ORDER BY o.fecha_pedido DESC
    LIMIT p_limit OFFSET p_offset;
END