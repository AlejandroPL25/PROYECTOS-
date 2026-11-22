CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_aprobar_solicitud_status`(
    IN p_solicitud_id INT,
    IN p_admin_id INT,
    IN p_tipo_decision VARCHAR(50),
    IN p_comentario TEXT -- 1. Agregar este parámetro
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_nuevo_status_id INT;
    DECLARE v_nombre_admin VARCHAR(100);

    -- Obtener nombre del admin para guardarlo como texto si es necesario
    SELECT CONCAT(nombre, ' ', apellido) INTO v_nombre_admin FROM administradores WHERE id = p_admin_id;

    SELECT order_id, status_solicitado INTO v_order_id, v_nuevo_status_id 
    FROM solicitudes_autorizacion 
    WHERE id = p_solicitud_id;

    IF v_order_id IS NOT NULL THEN
        -- Actualizar la solicitud con el comentario
        UPDATE solicitudes_autorizacion 
        SET estado = 'Aprobado', 
            autorizado_por = p_admin_id, 
            fecha_autorizacion = NOW(),
            motivo = CONCAT(motivo, ' | Admin: ', p_comentario) -- Opcional: guardar comentario aquí
        WHERE id = p_solicitud_id;

        -- Actualizar tabla de autorizaciones_resurtido (AQUÍ ES DONDE FALTABA)
        DELETE FROM autorizaciones_resurtido WHERE order_id = v_order_id;
        INSERT INTO autorizaciones_resurtido (order_id, autorizado, tipo_permiso, autorizado_por, comentario) 
        VALUES (v_order_id, 'autorizado', p_tipo_decision, v_nombre_admin, p_comentario);
    END IF;
END