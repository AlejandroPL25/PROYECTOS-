CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_admin_reporte_tiempo`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        CONCAT(op.nombre, ' ', IFNULL(op.apellido, '')) AS operador,
        ROUND(AVG(TIMESTAMPDIFF(SECOND, o.started_at, o.finished_at)) / 3600.0, 2) AS promedio_horas,
        COUNT(o.id) AS pedidos_completados
    FROM orders o
    JOIN operadores op ON o.id_operador = op.id
    WHERE o.status IN ('Surtido', 'Enviado', 'Entregado')
      AND o.started_at >= p_fecha_inicio 
      AND o.finished_at <= p_fecha_fin
      AND (p_operador_id = 0 OR op.id = p_operador_id)
      AND TIMESTAMPDIFF(HOUR, o.started_at, o.finished_at) <= 24
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    GROUP BY op.id;
END