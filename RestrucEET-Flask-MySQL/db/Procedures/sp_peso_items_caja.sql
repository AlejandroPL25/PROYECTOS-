CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_peso_items_caja`(IN p_id_pedido_caja INT)
BEGIN
    SELECT IFNULL(SUM(p.peso_producto),0) AS p_peso_items
    FROM registration r
    JOIN products p ON r.upc = p.upc
    WHERE r.id_pedido_caja = p_id_pedido_caja
    AND r.status = 'Surtido';
END