-- Datos básicos de una caja/pallet.
CREATE PROCEDURE `sp_obtener_caja_surtido_por_id`(IN p_id INT)
BEGIN
    SELECT id, id_order, numero_caja, es_pallet, estado, parent_bulto_id
    FROM pedido_cajas_surtido
    WHERE id = p_id;
END