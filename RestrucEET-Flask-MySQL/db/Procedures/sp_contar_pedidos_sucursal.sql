-- Total de pedidos visibles para una sucursal.
CREATE PROCEDURE `sp_contar_pedidos_sucursal`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT COUNT(id) AS total
    FROM orders
    WHERE (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(grupo_almacen, '')) <> 'ALMACENES MEXICO')
      );
END