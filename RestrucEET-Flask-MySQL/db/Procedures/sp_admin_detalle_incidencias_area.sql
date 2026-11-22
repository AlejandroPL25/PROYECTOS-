CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_admin_detalle_incidencias_area`(
    IN p_fecha_inicio DATETIME, 
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT, 
    IN p_etiqueta VARCHAR(255), 
    IN p_limit INT, IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT o.orden_surtido, inc.tipo, inc.descripcion, DATE_FORMAT(inc.created_at, '%d/%m/%Y %H:%i') as fecha,
           COUNT(*) OVER() AS total_registros
    FROM (
        SELECT id, order_id, area_responsable, tipo, descripcion, created_at FROM order_incidencias WHERE tipo <> 'Cancelacion Cliente'
        UNION ALL
        SELECT id, order_id, 'Almacén / Inventario' AS area_responsable, tipo, descripcion, created_at FROM product_incidencias WHERE tipo <> 'Cancelacion Cliente'
    ) inc
    JOIN orders o ON inc.order_id = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE inc.created_at >= p_fecha_inicio AND inc.created_at <= p_fecha_fin
      AND (p_operador_id = 0 OR o.id_operador = p_operador_id)
      AND IFNULL(NULLIF(TRIM(inc.area_responsable), ''), 'Sin Área Asignada') = p_etiqueta
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      -- FILTRO CLAVE: Validación del operador
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    ORDER BY inc.created_at DESC
    LIMIT p_limit OFFSET p_offset;
END