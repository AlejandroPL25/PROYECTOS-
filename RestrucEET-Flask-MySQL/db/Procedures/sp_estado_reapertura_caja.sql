-- Banderas de reapertura de cajas: solicitud pendiente / permiso aprobado.
CREATE PROCEDURE `sp_estado_reapertura_caja`(IN p_order_id INT)
BEGIN
    SELECT
        EXISTS (SELECT 1 FROM solicitudes_autorizacion
                WHERE order_id = p_order_id
                  AND status_solicitado = 99
                  AND estado = 'Pendiente') AS solicitud_pendiente,
        EXISTS (SELECT 1 FROM autorizaciones_resurtido
                WHERE order_id = p_order_id
                  AND tipo_permiso = 'reapertura_caja'
                  AND autorizado = 'autorizado') AS reapertura_aprobada;
END