-- Operadores (no choferes) visibles para una sucursal.
CREATE PROCEDURE `sp_listar_operadores_sucursal`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT id, nombre, apellido
    FROM operadores
    WHERE tipo_empleado <> 'Chofer'
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS'
           OR UPPER(TRIM(IFNULL(sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    ORDER BY nombre ASC;
END