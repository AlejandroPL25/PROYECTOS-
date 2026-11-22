CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_contar_incidencias_busqueda`(
    IN p_search_term VARCHAR(255),
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT COUNT(*) AS total FROM (
        SELECT o.id
        FROM orders o
        INNER JOIN order_incidencias oi ON o.id = oi.order_id
        WHERE 
            (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
        GROUP BY o.id, o.orden_surtido, o.cliente
        HAVING 
            o.orden_surtido LIKE p_search_term
            OR o.cliente LIKE p_search_term
            OR GROUP_CONCAT(DISTINCT oi.tipo SEPARATOR ', ') LIKE p_search_term
            OR GROUP_CONCAT(DISTINCT oi.area_responsable SEPARATOR ', ') LIKE p_search_term
    ) AS sub;
END