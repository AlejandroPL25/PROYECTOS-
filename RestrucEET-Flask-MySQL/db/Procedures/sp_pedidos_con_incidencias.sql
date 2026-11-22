CREATE DEFINER=`root`@`localhost`
PROCEDURE `sp_pedidos_con_incidencias`()
BEGIN

    SELECT 
        o.id,
        o.orden_surtido,
        o.cliente,

        DATE_FORMAT(o.fecha_pedido, '%d/%m/%Y %H:%i') AS fecha_pedido,

        COUNT(oi.id) AS total_incidencias,

        GROUP_CONCAT(DISTINCT oi.tipo SEPARATOR ', ') AS incidencias,

        GROUP_CONCAT(DISTINCT oi.area_responsable SEPARATOR ', ') AS areas_responsables

    FROM orders o

    INNER JOIN order_incidencias oi 
        ON o.id = oi.order_id

    GROUP BY 
        o.id,
        o.orden_surtido,
        o.cliente,
        o.fecha_pedido

    ORDER BY o.fecha_pedido DESC;

END