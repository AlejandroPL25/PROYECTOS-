-- Guarda el hash de contraseña de un operador.
CREATE PROCEDURE `sp_actualizar_contrasena_operador`(IN p_id INT, IN p_hash VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE operadores
    SET contrasena = p_hash
    WHERE id = p_id;
END