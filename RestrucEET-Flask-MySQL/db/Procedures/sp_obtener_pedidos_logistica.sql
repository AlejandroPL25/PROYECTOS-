CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_pedidos_logistica`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        o.orden_surtido,
        o.factura,
        o.cliente,
        o.direccion_envio,
        o.fecha_entrega,
        o.created_at,
        o.finished_at,
        o.status,
        e.paqueteria AS paqueteria_asignada,
        COALESCE(
            NULLIF(
                CONCAT_WS(' y ',
                    CASE WHEN SUM(CASE WHEN pcs.es_pallet = 1 THEN 1 ELSE 0 END) > 0 
                    THEN CONCAT(SUM(CASE WHEN pcs.es_pallet = 1 THEN 1 ELSE 0 END), IF(SUM(CASE WHEN pcs.es_pallet = 1 THEN 1 ELSE 0 END) = 1, ' Pallet', ' Pallets')) ELSE NULL END,
                    CASE WHEN SUM(CASE WHEN pcs.es_pallet = 0 AND pcs.parent_bulto_id IS NULL THEN 1 ELSE 0 END) > 0 
                    THEN CONCAT(SUM(CASE WHEN pcs.es_pallet = 0 AND pcs.parent_bulto_id IS NULL THEN 1 ELSE 0 END), IF(SUM(CASE WHEN pcs.es_pallet = 0 AND pcs.parent_bulto_id IS NULL THEN 1 ELSE 0 END) = 1, ' Caja', ' Cajas')) ELSE NULL END
                ), 
            ''), 
        'Sin empaque') AS volumen
    FROM orders o
    LEFT JOIN pedido_cajas_surtido pcs 
        ON o.id = pcs.id_order 
        AND pcs.estado != 'CANCELADO'
    LEFT JOIN envios e 
        ON o.orden_surtido = e.orden_surtido
    WHERE o.status IN ('En curso', 'Surtido')
      AND (o.finished_at >= '2026-07-29' OR o.finished_at IS NULL)
      AND (o.created_at >= '2026-07-29' OR o.created_at IS NULL)
      AND (o.finished_at >= DATE_SUB(NOW(), INTERVAL 2 WEEK) OR o.finished_at IS NULL)
      AND (o.tipo_origen != 'ecommerce' OR o.tipo_origen IS NULL)
      AND (o.numero_cliente NOT IN ('00990','00936', '00970', '05633', '05792', '04710', '07457') OR o.numero_cliente IS NULL)
      AND (
            LOWER(o.cliente) NOT LIKE '%mercado%'
        AND LOWER(o.cliente) NOT LIKE '%distribuidor%'
        AND LOWER(o.cliente) NOT LIKE '%amazon%'
        AND LOWER(o.cliente) NOT LIKE '%shopify%'
      )
      -- FILTRO ESTRICTO POR SUCURSAL (Sin opción de anulación)
      AND (
            (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR 
            (UPPER(TRIM(p_sucursal)) != 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
      )
    GROUP BY  
        o.id, o.orden_surtido, o.factura, o.cliente, o.direccion_envio, 
        o.fecha_entrega, o.finished_at, o.status, e.paqueteria
    ORDER BY o.finished_at DESC;
END