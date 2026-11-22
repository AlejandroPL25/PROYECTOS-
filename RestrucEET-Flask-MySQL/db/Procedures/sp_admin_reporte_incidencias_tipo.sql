CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_admin_reporte_incidencias_tipo`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        UPPER(TRIM(inc.tipo)) AS tipo_normalizado,
        COUNT(inc.id) AS total
    FROM (
        SELECT id, order_id, tipo, created_at FROM order_incidencias WHERE tipo <> 'Cancelacion Cliente'
        UNION ALL
        SELECT id, order_id, tipo, created_at FROM product_incidencias WHERE tipo <> 'Cancelacion Cliente'
    ) inc
    JOIN orders o ON inc.order_id = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE inc.created_at >= p_fecha_inicio 
      AND inc.created_at <= p_fecha_fin
      AND (p_operador_id = 0 OR o.id_operador = p_operador_id)
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      -- FILTRO CLAVE: Validación del operador
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    GROUP BY tipo_normalizado
    ORDER BY total DESC;
END