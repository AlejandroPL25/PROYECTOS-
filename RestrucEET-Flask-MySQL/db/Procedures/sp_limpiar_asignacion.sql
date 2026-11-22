CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_limpiar_asignacion`(
    IN p_orden_surtido INT
)
BEGIN
    -- 1. Borramos cualquier registro previo de envíos para esta orden
    DELETE FROM envios 
    WHERE orden_surtido = p_orden_surtido;
    
    -- 2. Por seguridad, regresamos el estatus a 'Surtido'
    -- Así, si la transacción falla a la mitad, la orden no se queda
    -- falsamente marcada como 'Enviado' sin tener un camión asignado.
    UPDATE orders 
    SET status = 'Surtido' 
    WHERE orden_surtido = p_orden_surtido 
      AND status = 'Enviado';
END