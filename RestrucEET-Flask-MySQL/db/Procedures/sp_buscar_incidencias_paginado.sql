CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_buscar_incidencias_paginado`(
    IN p_search_term VARCHAR(255),
    IN p_limit INT,
    IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        o.id,
        o.orden_surtido,
        o.cliente,
        DATE_FORMAT(o.fecha_pedido, '%d/%m/%Y %H:%i') AS fecha_pedido,
        COUNT(oi.id) AS total_incidencias,
        GROUP_CONCAT(DISTINCT oi.tipo SEPARATOR ', ') AS incidencias,
        GROUP_CONCAT(DISTINCT oi.area_responsable SEPARATOR ', ') AS areas_responsables
    FROM orders o
    INNER JOIN order_incidencias oi ON o.id = oi.order_id
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    GROUP BY 
        o.id, o.orden_surtido, o.cliente, o.fecha_pedido
    HAVING 
        o.orden_surtido LIKE p_search_term
        OR o.cliente LIKE p_search_term
        OR incidencias LIKE p_search_term
        OR areas_responsables LIKE p_search_term
    ORDER BY o.fecha_pedido DESC
    LIMIT p_limit OFFSET p_offset;
END