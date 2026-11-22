CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_catalogo_disponible_pallets`()
BEGIN
SELECT 
        id,
        nombre_pallet AS nombre_caja,
        largo,
        ancho,
        alto_maximo AS alto,
        peso_vacio AS peso_vacia,
        capacidad_peso_kg,
        stock_disponible
    FROM catalogo_pallets
    WHERE stock_disponible > 0;
END