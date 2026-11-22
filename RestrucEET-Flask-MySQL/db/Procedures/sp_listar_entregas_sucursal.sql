-- Pedidos entregados visibles para una sucursal.
CREATE PROCEDURE `sp_listar_entregas_sucursal`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT id, orden_surtido, cliente, recibido_por, status, created_at
    FROM orders
    WHERE status = 'Entregado'
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
    ORDER BY id DESC;
END