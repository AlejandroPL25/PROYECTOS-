CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_peso_caja_vacia`(IN p_id_catalogo_caja INT)
BEGIN
    SELECT IFNULL(peso_vacia, 0) AS p_peso_caja
    FROM catalogo_cajas
    WHERE id = p_id_catalogo_caja;
END