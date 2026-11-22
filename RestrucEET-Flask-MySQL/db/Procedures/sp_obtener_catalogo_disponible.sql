CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_catalogo_disponible`()
BEGIN
    SELECT id, nombre_caja, largo, ancho, alto, stock_disponible 
    FROM catalogo_cajas 
    WHERE stock_disponible > 0;
END