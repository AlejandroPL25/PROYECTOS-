CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_admin_ver_pedido_detalle`(IN p_id INT)
BEGIN
    SELECT
        o.id,
        o.cliente,
        o.referencia,
        o.orden_surtido,
        o.warehouse,
        o.fecha_pedido,
        o.fecha_entrega,
        o.direccion_envio,
        o.status,
        o.finished_at,
        o.started_at,
        o.id_operador,
        o.tiempo_pausado_segundos,
        o.auditado,             
        o.auditor_nombre,       
        op.nombre AS operador_nombre,
        op.apellido as operador_apellido,
        
        -- Aquí está la magia: Segundos totales menos los segundos pausados, convertido a formato de hora
        SEC_TO_TIME(
            TIMESTAMPDIFF(SECOND, o.started_at, o.finished_at) - IFNULL(o.tiempo_pausado_segundos, 0)
        ) AS duracion_total
        
    FROM orders o
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE o.id = p_id;
END