-- Credenciales de administradores (solo para la migración a hash).
CREATE PROCEDURE `sp_listar_credenciales_admin`()
BEGIN
    SELECT id, contrasena
    FROM administradores;
END