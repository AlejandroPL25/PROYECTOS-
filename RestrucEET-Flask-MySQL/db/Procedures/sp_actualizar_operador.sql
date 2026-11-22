CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_actualizar_operador`(
	in p_id_operador int, 
	in p_orden_surtido int)
BEGIN
	UPDATE orders
	SET
        id_operador = p_id_operador,
        -- Solo asigna la fecha si es la primera vez (si es NULL)
        started_at = IFNULL(started_at, NOW()),
        -- Cambia el estado a 'En curso' si estaba 'Pendiente'
        status = IF(status = 'Pendiente', 'En curso', status)
    -- Candado: un pedido en 'Surtiendo' solo existe para el tracking del
    -- cliente; el ERP todavía lo está surtiendo. Sin esta condición se le
    -- asignaría operador y se sellaría started_at sobre un pedido que aún no
    -- es empacable, ensuciando los tiempos del stepper.
    WHERE orden_surtido = p_orden_surtido AND status <> 'Surtiendo';
END