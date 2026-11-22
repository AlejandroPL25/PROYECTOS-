CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_cajas_por_order`(IN p_order_id INT)
BEGIN
    SELECT 
        pcs.id,
        o.orden_surtido, 
        o.cliente,
        o.direccion_envio,
        pcs.numero_caja,
        pcs.es_pallet,
        CONCAT(IFNULL(op.nombre, 'Operador'), ' ', IFNULL(op.apellido, '')) AS nombre_operador,
        IFNULL(pcs.closed_at, CURRENT_TIMESTAMP) AS closed_at
    FROM pedido_cajas_surtido pcs
    JOIN orders o ON pcs.id_order = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE pcs.id_order = p_order_id
    ORDER BY pcs.numero_caja ASC;
END