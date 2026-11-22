CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_admin_reporte_desglose_cajas`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        CONCAT(op.nombre, ' ', IFNULL(op.apellido, '')) AS operador,
        SUM(CASE WHEN b.total_bultos = 1 THEN 1 ELSE 0 END) AS pedidos_1_bulto,
        SUM(CASE WHEN b.total_bultos BETWEEN 2 AND 3 THEN 1 ELSE 0 END) AS pedidos_2_3_bultos,
        SUM(CASE WHEN b.total_bultos >= 4 THEN 1 ELSE 0 END) AS pedidos_4_mas_bultos
    FROM orders o
    JOIN operadores op ON o.id_operador = op.id
    JOIN (
        SELECT id_order, COUNT(*) as total_bultos
        FROM pedido_cajas_surtido
        WHERE parent_bulto_id IS NULL AND estado != 'CANCELADO'
        GROUP BY id_order
    ) b ON o.id = b.id_order
    WHERE o.status IN ('Surtido', 'Enviado', 'Entregado')
      AND o.started_at >= p_fecha_inicio 
      AND o.finished_at <= p_fecha_fin
      AND (p_operador_id = 0 OR op.id = p_operador_id)
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    GROUP BY op.id;
END