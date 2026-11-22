CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_siguiente_caja_cerrada`(
    IN p_order_id INT
)
BEGIN
    SELECT pcs.*, cc.largo, cc.ancho, cc.alto 
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_caja_master = cc.id
    WHERE pcs.id_order = p_order_id AND pcs.estado = 'CERRADA' 
    ORDER BY pcs.numero_caja ASC LIMIT 1;
END