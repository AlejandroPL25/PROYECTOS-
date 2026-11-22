-- Guías de paquetería de una orden.
CREATE PROCEDURE `sp_listar_guias_orden`(IN p_orden_surtido INT)
BEGIN
    SELECT guia
    FROM envios_guias
    WHERE orden_surtido = p_orden_surtido
    ORDER BY id;
END