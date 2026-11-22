-- Paquetería y orden asociadas a una guía u orden de surtido.
CREATE PROCEDURE `sp_identificar_proveedor_guia`(IN p_termino VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT e.paqueteria, e.orden_surtido
    FROM envios e
    LEFT JOIN envios_guias g ON g.orden_surtido = e.orden_surtido
    WHERE g.guia = p_termino COLLATE utf8mb4_general_ci
       OR e.orden_surtido = p_termino
    LIMIT 1;
END