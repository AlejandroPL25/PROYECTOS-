-- Sucursal asignada a un administrador.
CREATE PROCEDURE `sp_obtener_sucursal_admin`(IN p_admin_id INT)
BEGIN
    SELECT sucursal
    FROM administradores
    WHERE id = p_admin_id;
END