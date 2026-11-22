-- Página de órdenes del buscador de vendedores.
CREATE PROCEDURE `sp_tracking_buscar_ordenes`(IN p_q VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_q_orden INT, IN p_orden_surtido INT, IN p_grupo_almacen VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_status VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_fecha_inicio DATETIME, IN p_fecha_fin DATETIME, IN p_limit INT, IN p_offset INT)
BEGIN
    SELECT o.id, o.status, o.cliente, o.referencia, o.factura,
           o.orden_surtido, o.fecha_pedido, o.fecha_entrega,
           o.created_at, o.surtido_at, o.started_at, o.finished_at, o.enviado_at,
           o.tiempo_pausado_segundos, o.grupo_almacen, o.recibido_por,
           CONCAT_WS(' ', op.nombre, op.apellido) AS empacador
    FROM orders o
    LEFT JOIN operadores op ON op.id = o.id_operador
    WHERE (p_q IS NULL OR p_q = ''
           OR o.cliente        LIKE CONCAT('%', p_q, '%')
           OR o.referencia     LIKE CONCAT('%', p_q, '%')
           OR o.factura        LIKE CONCAT('%', p_q, '%')
           OR o.numero_cliente LIKE CONCAT('%', p_q, '%')
           OR o.orden_surtido IN (SELECT orden_surtido FROM envios_guias
                                  WHERE guia LIKE CONCAT('%', p_q, '%') COLLATE utf8mb4_general_ci)
           OR (p_q_orden IS NOT NULL AND o.orden_surtido = p_q_orden))
      AND (p_orden_surtido IS NULL OR o.orden_surtido = p_orden_surtido)
      AND (p_grupo_almacen IS NULL OR p_grupo_almacen = '' OR o.grupo_almacen = p_grupo_almacen)
      AND (p_status IS NULL OR p_status = '' OR o.status = p_status)
      AND o.fecha_pedido >= p_fecha_inicio
      AND (p_fecha_fin IS NULL OR o.fecha_pedido <= p_fecha_fin)
    ORDER BY o.fecha_pedido DESC
    LIMIT p_limit OFFSET p_offset;
END