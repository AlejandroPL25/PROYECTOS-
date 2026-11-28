-- Estado detallado de un pedido para el asistente de ayuda (respeta la sucursal).
CREATE PROCEDURE `sp_asistente_consultar_pedido`(IN p_orden_surtido VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    -- Radiografía de un pedido para que el asistente explique en qué paso va y qué falta.
    -- Respeta la misma regla de sucursal que el resto del sistema.
    SELECT o.id, o.orden_surtido, o.cliente, o.referencia, o.status, o.auditado, o.tipo_origen,
           o.grupo_almacen, o.fecha_pedido, o.started_at, o.finished_at, o.fecha_entrega,
           CONCAT_WS(' ', op.nombre, op.apellido) AS empacador,
           (SELECT IFNULL(SUM(c.amount), 0) FROM content c WHERE c.id_order = o.id) AS piezas_totales,
           (SELECT COUNT(*) FROM registration r
             WHERE r.order_id = o.id AND r.status = 'Surtido') AS piezas_escaneadas,
           (SELECT COUNT(*) FROM pedido_cajas_surtido p WHERE p.id_order = o.id) AS cajas_total,
           (SELECT COUNT(*) FROM pedido_cajas_surtido p
             WHERE p.id_order = o.id AND p.estado IN ('ABIERTA', 'PENDIENTE')
               AND p.total_esperado > 0) AS cajas_abiertas,
           (SELECT COUNT(*) FROM pedido_cajas_surtido p
             WHERE p.id_order = o.id AND p.estado <> 'VALIDADA'
               AND EXISTS (SELECT 1 FROM registration r WHERE r.id_pedido_caja = p.id)) AS cajas_sin_validar_peso,
           (SELECT COUNT(*) FROM evidencias_pedido e
             WHERE e.order_id = o.id AND e.tipo = 'ANTES_PESO') AS fotos_antes,
           (SELECT COUNT(*) FROM evidencias_pedido e
             WHERE e.order_id = o.id AND e.tipo = 'DESPUES_PESO') AS fotos_despues,
           (SELECT COUNT(*) FROM solicitudes_autorizacion s
             WHERE s.order_id = o.id AND s.estado = 'Pendiente') AS solicitudes_pendientes,
           (SELECT COUNT(*) FROM order_incidencias i WHERE i.order_id = o.id) AS incidencias,
           (SELECT e.paqueteria FROM envios e WHERE e.orden_surtido = o.orden_surtido LIMIT 1) AS paqueteria
    FROM orders o
    LEFT JOIN operadores op ON op.id = o.id_operador
    WHERE o.orden_surtido = p_orden_surtido
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
    LIMIT 1;
END