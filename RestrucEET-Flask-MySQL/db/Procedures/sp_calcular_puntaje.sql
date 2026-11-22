CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_calcular_puntaje`(
    IN p_id INT,
    IN p_alto VARCHAR(50),
    IN p_ancho VARCHAR(50),
    IN p_largo VARCHAR(50)
)
BEGIN
    DECLARE v_alto DECIMAL(10,2);
    DECLARE v_ancho DECIMAL(10,2);
    DECLARE v_largo DECIMAL(10,2);
    DECLARE v_volumen DECIMAL(15,2);
    DECLARE v_puntaje INT;

    -- default 1 si es NULL o 0
    SET v_alto = IFNULL(NULLIF(CAST(REGEXP_REPLACE(IFNULL(p_alto,''),'[^0-9.]','') AS DECIMAL(10,2)),0),1);
    SET v_ancho = IFNULL(NULLIF(CAST(REGEXP_REPLACE(IFNULL(p_ancho,''),'[^0-9.]','') AS DECIMAL(10,2)),0),1);
    SET v_largo = IFNULL(NULLIF(CAST(REGEXP_REPLACE(IFNULL(p_largo,''),'[^0-9.]','') AS DECIMAL(10,2)),0),1);

    SET v_volumen = v_alto * v_ancho * v_largo;

    IF v_volumen <= 10000 THEN
        SET v_puntaje = 1;
    ELSEIF v_volumen <= 80000 THEN
        SET v_puntaje = 2;
    ELSE
        SET v_puntaje = 3;
    END IF;

    INSERT INTO puntaje(id_product, puntaje_val)
    VALUES (p_id, v_puntaje)
    -- Corregimos el nombre de la columna en el UPDATE:
    ON DUPLICATE KEY UPDATE puntaje_val = v_puntaje; 
END