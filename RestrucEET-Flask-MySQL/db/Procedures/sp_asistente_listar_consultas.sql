-- Últimas preguntas hechas al asistente, para detectar dudas frecuentes.
CREATE PROCEDURE `sp_asistente_listar_consultas`(IN p_limit INT)
BEGIN
    SELECT a.id, a.tipo_usuario, a.rol, a.pagina, a.pregunta, a.herramientas, a.exito, a.created_at,
           CASE a.tipo_usuario
               WHEN 'admin' THEN (SELECT CONCAT_WS(' ', ad.nombre, ad.apellido)
                                  FROM administradores ad WHERE ad.id = a.usuario_id)
               ELSE (SELECT CONCAT_WS(' ', op.nombre, op.apellido)
                     FROM operadores op WHERE op.id = a.usuario_id)
           END AS usuario
    FROM asistente_consultas a
    ORDER BY a.created_at DESC, a.id DESC
    LIMIT p_limit;
END