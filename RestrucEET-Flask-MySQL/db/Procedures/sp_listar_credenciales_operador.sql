-- Credenciales de operadores (solo para la migración a hash).
CREATE PROCEDURE `sp_listar_credenciales_operador`()
BEGIN
    SELECT id, contrasena
    FROM operadores;
END