-- Conteo de cajas hijas para varios contenedores a la vez.
CREATE PROCEDURE `sp_contar_cajas_hijas_lista`(IN p_ids_json JSON)
BEGIN
    -- p_ids_json: arreglo JSON de ids de contenedores padre, ej. '[10, 11, 12]'
    SELECT pcs.parent_bulto_id, COUNT(*) AS total
    FROM pedido_cajas_surtido pcs
    JOIN JSON_TABLE(p_ids_json, '$[*]'
                    COLUMNS (id_padre INT PATH '$')) AS lista
      ON pcs.parent_bulto_id = lista.id_padre
    GROUP BY pcs.parent_bulto_id;
END