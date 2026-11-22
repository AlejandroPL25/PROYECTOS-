CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_ultima_caja`(
	IN p_order_id INT,
    IN p_es_pallet TINYINT(1) -- <--- NUEVO PARÁMETRO
)
BEGIN
    SELECT numero_caja, id_caja_master, orden_surtido 
    FROM pedido_cajas_surtido 
    WHERE id_order = p_order_id 
      AND es_pallet = p_es_pallet -- <--- FILTRAMOS POR TIPO
    ORDER BY numero_caja DESC 
    LIMIT 1;
END