CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_evidencias_empaque`(IN p_orden_surtido INT)
BEGIN
    SELECT ep.tipo, ep.ruta_archivo
    FROM evidencias_pedido ep
    INNER JOIN orders o ON o.id = ep.order_id
    WHERE o.orden_surtido = p_orden_surtido
      AND ep.tipo IN ('ANTES_PESO', 'DESPUES_PESO');
END
