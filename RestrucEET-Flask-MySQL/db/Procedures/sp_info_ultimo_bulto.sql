CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_info_ultimo_bulto`(IN p_order_id INT
)
BEGIN
    SELECT numero_caja, id_caja_master, orden_surtido
    FROM pedido_cajas_surtido
    WHERE id_order = p_order_id
    ORDER BY numero_caja DESC
    LIMIT 1;
END