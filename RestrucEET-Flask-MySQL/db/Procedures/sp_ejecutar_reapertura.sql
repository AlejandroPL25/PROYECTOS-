CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_ejecutar_reapertura`(
    IN p_order_id INT,
    IN p_id_pedido_caja INT,
    IN p_piezas_extra INT
)
BEGIN
    -- 1. Reabrimos la caja y le sumamos la capacidad extra solicitada
    -- (Es necesario sumar capacidad para que la pistola te deje meter más piezas)
    UPDATE pedido_cajas_surtido
    SET estado = 'ABIERTA',
        total_esperado = total_esperado + p_piezas_extra,
        closed_at = NULL
    WHERE id = p_id_pedido_caja;

    -- 2. Borramos el permiso para que se consuma y no lo vuelva a usar
    DELETE FROM autorizaciones_resurtido
    WHERE order_id = p_order_id AND tipo_permiso = 'reapertura_caja';
END
