CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_catalogo_pallets_volumen`()
BEGIN
    SELECT 
        id,
        nombre_pallet AS nombre,
        largo,
        ancho,
        alto_maximo AS alto,
        peso_vacio AS peso_vacia,
        capacidad_peso_kg
    FROM catalogo_pallets
    ORDER BY (largo * ancho * alto_maximo) DESC;
END