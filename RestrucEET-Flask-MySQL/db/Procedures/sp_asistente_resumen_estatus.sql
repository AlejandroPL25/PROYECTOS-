-- Resumen de pedidos por estatus y solicitudes pendientes de una sucursal.
CREATE PROCEDURE `sp_asistente_resumen_estatus`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    -- Panorama de la operación para administradores: pedidos por estatus y solicitudes pendientes.
    SELECT CAST(o.status AS CHAR) AS concepto, COUNT(*) AS total
    FROM orders o
    WHERE (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
    GROUP BY o.status

    UNION ALL

    SELECT 'Solicitudes pendientes de autorizar' AS concepto, COUNT(*) AS total
    FROM solicitudes_autorizacion s
    JOIN orders o ON o.id = s.order_id
    WHERE s.estado = 'Pendiente'
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      );
END