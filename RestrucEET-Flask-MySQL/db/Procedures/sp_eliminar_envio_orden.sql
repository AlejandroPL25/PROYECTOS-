-- Quita la asignación de envío de una orden (para reasignarla).
CREATE PROCEDURE `sp_eliminar_envio_orden`(IN p_orden_surtido VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    DELETE FROM envios
    WHERE orden_surtido = p_orden_surtido;
END