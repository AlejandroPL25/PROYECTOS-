CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_envios_locales`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        DATE_FORMAT(o.finished_at, '%d/%m/%Y') AS fecha,
        DATE_FORMAT(o.finished_at, '%h:%i %p') AS hora,
        o.orden_surtido,
        o.factura,
        o.cliente,
        COALESCE(
            (SELECT CONCAT_WS(' y ',
                CASE WHEN SUM(es_pallet = 1) > 0 THEN CONCAT(SUM(es_pallet = 1), ' Pallet(s)') ELSE NULL END,
                CASE WHEN SUM(es_pallet = 0 AND parent_bulto_id IS NULL) > 0 THEN CONCAT(SUM(es_pallet = 0 AND parent_bulto_id IS NULL), ' Caja(s)') ELSE NULL END
            )
            FROM pedido_cajas_surtido 
            WHERE id_order = o.id AND estado != 'CANCELADO'), 
        'Sin empaque') AS formato_envio,
        CONCAT(op.nombre, ' ', op.apellido) AS chofer_nombre,
        e.unidad_transporte AS unidad,
        o.status AS estado,
        IF((SELECT COUNT(*) FROM evidencias_pedido WHERE order_id = o.id) > 0, 1, 0) AS tiene_evidencia
    FROM orders o
    INNER JOIN envios e ON o.orden_surtido = e.orden_surtido
    LEFT JOIN operadores op ON e.operador_id = op.id
    WHERE e.paqueteria = 'local'
    AND o.status IN ('Entregado', 'Enviado', 'Surtido') 
    -- FILTRO ESTRICTO DE SUCURSAL
    AND (
        (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
        OR 
        (UPPER(TRIM(p_sucursal)) != 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
    )
    GROUP BY 
        o.id, o.orden_surtido, o.cliente, o.finished_at, o.status,
        op.nombre, op.apellido, e.unidad_transporte
    ORDER BY o.finished_at DESC;
END