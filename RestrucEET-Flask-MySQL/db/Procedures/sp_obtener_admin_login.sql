-- Administrador activo por correo (incluye el hash para verificarlo en la app).
CREATE PROCEDURE `sp_obtener_admin_login`(IN p_correo VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT *
    FROM administradores
    WHERE correo = p_correo
      AND activo = 1
    LIMIT 1;
END