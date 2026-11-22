CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_incidencias_por_orden_surtido`(IN p_orden_surtido INT)
BEGIN
    SELECT 
        oi.id AS incidencia_id,
        oi.tipo,
        oi.descripcion,
        oi.area_responsable,
        oi.created_at AS fecha_incidencia,
        oi.id_operador,
        CONCAT(op.nombre, ' ', op.apellido) AS operador_nombre_completo,

        o.id AS order_id,
        o.cliente,
        o.referencia,
        o.orden_surtido,
        o.warehouse,
        o.grupo_almacen,
        o.direccion_envio,
        o.status,
        o.fecha_pedido

    FROM order_incidencias oi
    INNER JOIN orders o 
        ON oi.order_id = o.id
    LEFT JOIN operadores op
        ON oi.id_operador = op.id

    WHERE o.orden_surtido = p_orden_surtido

    ORDER BY oi.created_at DESC;

END