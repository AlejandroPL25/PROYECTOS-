CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_envios_paqueteria`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        DATE_FORMAT(o.finished_at, '%d/%m/%Y') AS fecha,
        DATE_FORMAT(o.finished_at, '%h:%i %p') AS hora,
        o.orden_surtido,
        o.factura,
        UPPER(e.paqueteria) AS paqueteria,
        COALESCE(GROUP_CONCAT(DISTINCT eg.guia SEPARATOR ', '), MAX(e.guia)) AS guia,
        o.cliente,
        COALESCE(
            (SELECT CONCAT_WS(' y ',
                CASE WHEN SUM(es_pallet = 1) > 0 THEN CONCAT(SUM(es_pallet = 1), ' Pallet(s)') ELSE NULL END,
                CASE WHEN SUM(es_pallet = 0 AND parent_bulto_id IS NULL) > 0 THEN CONCAT(SUM(es_pallet = 0 AND parent_bulto_id IS NULL), ' Caja(s)') ELSE NULL END
            )
            FROM pedido_cajas_surtido 
            WHERE id_order = o.id AND estado != 'CANCELADO'), 
        'Sin empaque') AS formato_envio,
        IF(
            (SELECT COUNT(id) 
             FROM pedido_cajas_surtido 
             WHERE id_order = o.id 
             AND parent_bulto_id IS NULL 
             AND guia_asignada IS NOT NULL 
             AND estado != 'CANCELADO') > 0, 
            1, 
            0
        ) AS guias_asignadas,
        IFNULL(CONCAT(op.nombre, ' ', op.apellido), UPPER(e.paqueteria)) AS chofer_nombre,
        e.unidad_transporte AS unidad,
        o.status AS estado,
        IF((SELECT COUNT(*) FROM evidencias_pedido WHERE order_id = o.id) > 0, 1, 0) AS tiene_evidencia
    FROM envios e
    INNER JOIN orders o ON e.orden_surtido = o.orden_surtido
    LEFT JOIN operadores op ON e.operador_id = op.id
    LEFT JOIN envios_guias eg ON eg.orden_surtido = o.orden_surtido
    WHERE e.paqueteria IN ('almex', 'estafeta', 'otro', 'paqueteria')
    AND o.status IN ('Surtido', 'Enviado', 'Entregado')
    -- FILTRO ESTRICTO DE SUCURSAL
    AND (
        (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
        OR 
        (UPPER(TRIM(p_sucursal)) != 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
    )
    GROUP BY 
        o.id, o.orden_surtido, o.factura, e.paqueteria, o.cliente, o.finished_at, o.status, op.nombre, op.apellido, e.unidad_transporte
    ORDER BY o.finished_at DESC;
END