CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_contar_incidencias`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT COUNT(DISTINCT o.id) AS total
    FROM orders o
    INNER JOIN order_incidencias oi ON o.id = oi.order_id
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        );
END