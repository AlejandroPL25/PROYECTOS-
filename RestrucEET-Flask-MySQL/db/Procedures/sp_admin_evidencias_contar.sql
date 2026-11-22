-- Total de pedidos con fotos de empaque (paginación del panel de evidencias).
CREATE PROCEDURE `sp_admin_evidencias_contar`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_busqueda VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT COUNT(DISTINCT o.id) AS total
    FROM orders o
    JOIN evidencias_pedido ep ON o.id = ep.order_id
    WHERE ep.tipo IN ('ANTES_PESO', 'DESPUES_PESO')
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
      AND (p_busqueda IS NULL OR p_busqueda = ''
           OR o.orden_surtido LIKE CONCAT('%', p_busqueda, '%')
           OR o.id LIKE CONCAT('%', p_busqueda, '%'));
END