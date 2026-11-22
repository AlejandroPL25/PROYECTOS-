-- Guías que coinciden por orden, factura o número de guía.
CREATE PROCEDURE `sp_buscar_guias_termino`(IN p_termino VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT eg.guia, eg.factura, eg.orden_surtido, e.paqueteria
    FROM envios_guias eg
    INNER JOIN envios e ON e.orden_surtido = eg.orden_surtido
    WHERE eg.orden_surtido = p_termino
       OR eg.factura = p_termino COLLATE utf8mb4_general_ci
       OR eg.guia = p_termino COLLATE utf8mb4_general_ci
    ORDER BY eg.id;
END