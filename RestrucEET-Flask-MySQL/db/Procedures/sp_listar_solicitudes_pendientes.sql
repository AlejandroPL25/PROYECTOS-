CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_listar_solicitudes_pendientes`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        sa.id AS solicitud_id,
        sa.order_id,
        sa.status_solicitado,
        sa.estado,
        sa.motivo,
        sa.autorizado_por,
        sa.fecha_creacion,
        sa.fecha_autorizacion,
        o.status AS status_actual
    FROM solicitudes_autorizacion sa
    INNER JOIN orders o ON o.id = sa.order_id
    WHERE (
           sa.estado = 'Pendiente' 
           OR (sa.estado IN ('Aprobado', 'Rechazado') AND sa.fecha_autorizacion >= DATE_SUB(NOW(), INTERVAL 1 WEEK))
        )
        AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    ORDER BY sa.fecha_creacion DESC;
END