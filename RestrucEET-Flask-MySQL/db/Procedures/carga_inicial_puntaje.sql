INSERT INTO puntaje (id_product, puntaje_val)
SELECT 
    id,
    CASE 
        WHEN (
            CAST(REGEXP_REPLACE(medida_alto_producto, '[^0-9.]', '') AS DECIMAL(10,2)) * 
            CAST(REGEXP_REPLACE(medida_ancho_producto, '[^0-9.]', '') AS DECIMAL(10,2)) * 
            CAST(REGEXP_REPLACE(medida_largo_producto, '[^0-9.]', '') AS DECIMAL(10,2))
        ) <= 10000 THEN 1
        WHEN (
            CAST(REGEXP_REPLACE(medida_alto_producto, '[^0-9.]', '') AS DECIMAL(10,2)) * 
            CAST(REGEXP_REPLACE(medida_ancho_producto, '[^0-9.]', '') AS DECIMAL(10,2)) * 
            CAST(REGEXP_REPLACE(medida_largo_producto, '[^0-9.]', '') AS DECIMAL(10,2))
        ) <= 80000 THEN 2
        ELSE 3
    END AS puntaje_calculado
FROM products;

