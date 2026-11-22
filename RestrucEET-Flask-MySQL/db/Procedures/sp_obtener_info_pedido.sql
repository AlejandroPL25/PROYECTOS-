CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_info_pedido`(IN p_order_id INT)
BEGIN
    SELECT 
        o.cliente, 
        IFNULL(r.tipo_envio, 'cajas') AS tipo_envio
    FROM orders o
    LEFT JOIN reglas_envio_clientes r 
        ON o.cliente = r.nombre_cliente
    WHERE o.id = p_order_id;
END