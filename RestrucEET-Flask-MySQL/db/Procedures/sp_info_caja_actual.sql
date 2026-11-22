CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_info_caja_actual`(IN p_id_pedido_caja INT)
BEGIN
    SELECT 
        pcs.total_esperado AS total_esperado, 
        pcs.es_pallet,
        pcs.modo_libre, 
        pcs.parent_bulto_id AS id_caja_padre,
        pcs.id_caja_master,  -- CORRECCIÓN: ¡Aquí está la columna que le faltaba a Python!
        (SELECT COUNT(*) FROM registration WHERE id_pedido_caja = p_id_pedido_caja) AS escaneados
    FROM pedido_cajas_surtido pcs
    WHERE pcs.id = p_id_pedido_caja;
END