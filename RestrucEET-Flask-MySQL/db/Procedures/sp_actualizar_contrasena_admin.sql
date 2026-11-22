-- Guarda el hash de contraseña de un administrador.
CREATE PROCEDURE `sp_actualizar_contrasena_admin`(IN p_id INT, IN p_hash VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE administradores
    SET contrasena = p_hash
    WHERE id = p_id;
END