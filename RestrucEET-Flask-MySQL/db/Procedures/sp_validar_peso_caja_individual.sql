CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_validar_peso_caja_individual`(
    IN p_id_pedido_caja INT, 
    IN p_peso_real DECIMAL(10,2) -- Recibimos el peso como decimal exacto
)
BEGIN
    DECLARE v_peso_productos DECIMAL(10,2);
    DECLARE v_peso_caja_vacia DECIMAL(10,2);
    DECLARE v_peso_esperado DECIMAL(10,2);
    DECLARE v_numero_caja INT;
    DECLARE v_es_pallet TINYINT(1);

    -- 1. Buscamos el peso de la caja vacía y si es pallet
    SELECT cc.peso_vacia, pcs.numero_caja, pcs.es_pallet 
    INTO v_peso_caja_vacia, v_numero_caja, v_es_pallet 
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_catalogo_caja = cc.id 
    WHERE pcs.id = p_id_pedido_caja;

    -- 2. Sumamos el peso de los productos que se metieron en ESTA caja
    SELECT SUM(p.peso_producto)
    INTO v_peso_productos
    FROM registration r
    INNER JOIN products p ON p.upc = r.upc
    WHERE r.id_pedido_caja = p_id_pedido_caja 
      AND r.status = 'Surtido';

    -- 3. Cálculo final: Peso de Productos + Peso de la Caja elegida
    SET v_peso_esperado = IFNULL(v_peso_productos, 0.000) + IFNULL(v_peso_caja_vacia, 0.000);

    -- 4. Resultado para la App
    SELECT 
        v_numero_caja AS numero_caja,
        v_es_pallet AS es_pallet, 
        p_peso_real AS peso_real,
        v_peso_esperado AS peso_esperado,
        (p_peso_real - v_peso_esperado) AS diferencia,
        CASE 
            -- Aumenté un poco el margen de tolerancia a 0.250 gramos por la caja de cartón y emplaye
            WHEN ABS(p_peso_real - v_peso_esperado) <= 0.250 THEN 'OK' 
            ELSE 'ERROR'
        END AS resultado;
END