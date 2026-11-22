-- Nombres de todos los operadores (lista de auditores).
CREATE PROCEDURE `sp_listar_nombres_operadores`()
BEGIN
    SELECT nombre, apellido
    FROM operadores;
END