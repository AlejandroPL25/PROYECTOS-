-- Total de órdenes que cumplen los filtros del buscador de vendedores.
CREATE PROCEDURE `sp_tracking_contar_ordenes`(IN p_q VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_q_orden INT, IN p_orden_surtido INT, IN p_grupo_almacen VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_status VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_fecha_inicio DATETIME, IN p_fecha_fin DATETIME)
BEGIN
    SELECT COUNT(DISTINCT o.id) AS total
    FROM orders o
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
      AND (p_fecha_fin IS NULL OR o.fecha_pedido <= p_fecha_fin);
END