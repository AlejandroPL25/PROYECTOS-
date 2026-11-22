CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_solicitudes_pendientes`()
BEGIN
    SELECT 
        o.id,
        o.cliente,
        CONCAT(op.nombre, ' ', op.apellido) AS operador,
        o.orden_surtido,
        o.status,
        o.finished_at AS fecha_cierre,
        o.fecha_pedido,
        ar.autorizado,
        ar.autorizado_por,
        ar.comentario,
        ar.fecha_autorizacion
    FROM orders o
    INNER JOIN operadores op 
        ON op.id = o.id_operador
    LEFT JOIN autorizaciones_resurtido ar
        ON ar.order_id = o.id
    WHERE o.status NOT IN ('Cancelado');
END