CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_pallet_por_defecto`()
BEGIN
    SELECT id, peso_vacio
    FROM catalogo_pallets
    ORDER BY (largo * ancho * alto_maximo) DESC
    LIMIT 1;
END