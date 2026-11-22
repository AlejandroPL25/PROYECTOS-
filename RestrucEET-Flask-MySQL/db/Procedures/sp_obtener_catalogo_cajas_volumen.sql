CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_catalogo_cajas_volumen`()
BEGIN
    SELECT *, (largo * ancho * alto) as volumen_caja 
    FROM catalogo_cajas 
    ORDER BY volumen_caja DESC;
END