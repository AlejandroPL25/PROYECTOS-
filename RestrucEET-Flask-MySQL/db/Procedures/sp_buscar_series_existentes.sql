-- De una lista de series, devuelve las que ya están registradas (detección de duplicados).
CREATE PROCEDURE `sp_buscar_series_existentes`(IN p_series_json JSON)
BEGIN
    -- p_series_json: arreglo JSON de series, ej. '["ABC123","ABC124"]'
    SELECT r.series_code
    FROM registration r
    JOIN JSON_TABLE(p_series_json, '$[*]'
                    COLUMNS (serie VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci PATH '$')) AS lista
      ON r.series_code = lista.serie;
END