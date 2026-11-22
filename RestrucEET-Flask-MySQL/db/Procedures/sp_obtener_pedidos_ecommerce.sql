CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_pedidos_ecommerce`()
BEGIN
    SELECT 
        id,
        cliente,
        referencia
    FROM orders
    WHERE numero_cliente IN ('00936', '00970', '05633', '05792', '04710','07457','00764')
    ORDER BY fecha_pedido DESC;
END