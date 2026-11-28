-- Guarda cada pregunta hecha al asistente (bitácora).
CREATE PROCEDURE `sp_asistente_registrar_consulta`(IN p_tipo_usuario VARCHAR(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_usuario_id INT, IN p_rol VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_pagina VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_pregunta TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_herramientas VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_tokens_entrada INT, IN p_tokens_salida INT, IN p_exito TINYINT)
BEGIN
    INSERT INTO asistente_consultas (tipo_usuario, usuario_id, rol, pagina, pregunta, herramientas,
                                     tokens_entrada, tokens_salida, exito)
    VALUES (p_tipo_usuario, p_usuario_id, p_rol, LEFT(p_pagina, 255), p_pregunta, p_herramientas,
            p_tokens_entrada, p_tokens_salida, p_exito);
END