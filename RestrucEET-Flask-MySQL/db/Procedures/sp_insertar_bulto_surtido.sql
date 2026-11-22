CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_insertar_bulto_surtido`(
	IN p_order_id INT, 
    IN p_orden_surtido INT, 
    IN p_id_caja_master INT, 
    IN p_id_catalogo_caja INT, 
    IN p_numero_caja INT, 
    IN p_total_esperado INT, 
    IN p_peso_esperado FLOAT,
    IN p_es_pallet TINYINT(1),
    IN p_modo_libre TINYINT(1),
    IN p_parent_bulto_id INT  -- NUEVO: Ahora sí va a saber quién es su padre
)
BEGIN
    INSERT INTO pedido_cajas_surtido 
    (id_order, orden_surtido, id_caja_master, id_catalogo_caja, numero_caja, total_esperado, peso_esperado, estado, es_pallet, modo_libre, parent_bulto_id)
    VALUES (p_order_id, p_orden_surtido, p_id_caja_master, p_id_catalogo_caja, p_numero_caja, p_total_esperado, p_peso_esperado, 'ABIERTA', p_es_pallet, p_modo_libre, p_parent_bulto_id);
    
    SELECT LAST_INSERT_ID() AS id_bulto;
END