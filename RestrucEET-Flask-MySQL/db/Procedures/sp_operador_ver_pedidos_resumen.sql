CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_operador_ver_pedidos_resumen`(
    IN p_area VARCHAR(20),
    IN p_sucursal VARCHAR(50),
    IN p_clientes_express JSON   -- arreglo JSON de números de cliente express (CLIENTES_EXPRESS del .env)
)
BEGIN
    SELECT
        o.id AS order_id,
        o.orden_surtido,
        o.cliente,
        o.numero_cliente,
        o.referencia,
        o.status,
        o.fecha_pedido,
        o.auditado,
        sa.id AS solicitud_id,
        sa.estado,
        sa.fecha_creacion,
        sa.fecha_autorizacion,
        sa.autorizado_por,
        (SELECT COUNT(*) 
         FROM solicitudes_autorizacion sa_check 
         WHERE sa_check.order_id = o.id 
           AND sa_check.estado = 'Pendiente'
           AND sa_check.status_solicitado IS NOT NULL) AS tiene_solicitud_pendiente
    FROM orders o
    LEFT JOIN solicitudes_autorizacion sa
        ON sa.id = (
            SELECT sa2.id
            FROM solicitudes_autorizacion sa2
            WHERE sa2.order_id = o.id
            ORDER BY sa2.fecha_creacion DESC
            LIMIT 1
        )
    WHERE
        o.fecha_pedido >= DATE_SUB(CURDATE(), INTERVAL 5 MONTH)
        AND o.status <> 'Surtiendo'
        AND (
            (p_area = 'Ambas')
            OR 
            (p_area = 'E-commerce' AND (
                IFNULL(JSON_CONTAINS(p_clientes_express, JSON_QUOTE(TRIM(LEADING '0' FROM TRIM(o.numero_cliente)))), 0) = 1
                OR LOWER(o.cliente) LIKE '%amazon%' 
                OR LOWER(o.cliente) LIKE '%mercado%' 
                OR LOWER(o.cliente) LIKE '%shopify%'
            ))
            OR 
            (p_area = 'General' AND NOT (
                IFNULL(JSON_CONTAINS(p_clientes_express, JSON_QUOTE(TRIM(LEADING '0' FROM TRIM(o.numero_cliente)))), 0) = 1
                OR LOWER(o.cliente) LIKE '%amazon%' 
                OR LOWER(o.cliente) LIKE '%mercado%' 
                OR LOWER(o.cliente) LIKE '%shopify%'
            ))
        )
        AND (
            (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR
            (UPPER(TRIM(p_sucursal)) != 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    ORDER BY o.fecha_pedido DESC;
END