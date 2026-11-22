CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_faltantes_pedido`(
IN p_order_id INT
)
BEGIN
    SELECT 
        IFNULL(SUM(amount),0) -
        IFNULL(
            (SELECT COUNT(*) 
             FROM registration 
             WHERE order_id = p_order_id 
             AND status = 'Surtido'),
        0) AS faltantes
    FROM content
    WHERE id_order = p_order_id;
END