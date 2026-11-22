CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_upc_libre`(IN p_order_id INT)
BEGIN
SELECT 
        c.upc, 
        SUM(c.amount) AS cantidad_total,
        IFNULL(
            (SELECT COUNT(*) 
             FROM registration r 
             WHERE r.order_id = p_order_id 
             AND r.upc = c.upc 
             AND r.status = 'Surtido'), 
        0) AS escaneados,
        SUM(c.amount) - IFNULL(
            (SELECT COUNT(*) 
             FROM registration r 
             WHERE r.order_id = p_order_id 
             AND r.upc = c.upc 
             AND r.status = 'Surtido'), 
        0) AS faltantes
    FROM content c
    WHERE c.id_order = p_order_id
    GROUP BY c.upc
    HAVING faltantes > 0;
END