-- Vincula una caja/pallet con una guía de paquetería.
CREATE PROCEDURE `sp_asignar_guia_caja`(IN p_id_caja INT, IN p_guia VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE pedido_cajas_surtido
    SET guia_asignada = p_guia
    WHERE id = p_id_caja;
END