CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_peso_producto`(IN p_upc VARCHAR(50))
BEGIN
    SELECT IFNULL(peso_producto, 0) AS p_peso_producto
    FROM products
    WHERE upc = p_upc;
END