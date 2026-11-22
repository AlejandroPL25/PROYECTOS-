-- Valor de puntaje de un producto por SKU.
CREATE PROCEDURE `sp_obtener_puntaje_por_sku`(IN p_sku VARCHAR(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT pu.puntaje_val
    FROM puntaje pu
    INNER JOIN products p ON pu.id_product = p.id
    WHERE p.sku = p_sku;
END