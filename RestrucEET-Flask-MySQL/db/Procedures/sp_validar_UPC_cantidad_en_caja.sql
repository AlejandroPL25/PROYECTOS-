CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_validar_UPC_cantidad_en_caja`(
    IN p_id_pedido_caja INT, 
    IN p_upc VARCHAR(50),
    IN p_cantidad_solicitada INT
)
BEGIN
    DECLARE v_cantidad_planeada INT DEFAULT 0;
    DECLARE v_cantidad_actual INT DEFAULT 0;
    DECLARE v_order_id INT;
    DECLARE v_modo_libre TINYINT(1);

    -- Saber si estamos en modo sugerido o modo libre
    SELECT id_order, modo_libre INTO v_order_id, v_modo_libre
    FROM pedido_cajas_surtido WHERE id = p_id_pedido_caja;

    IF v_modo_libre = 1 THEN
        -- MODO LIBRE: Validamos contra el TOTAL del pedido global
        SELECT IFNULL(SUM(amount), 0) INTO v_cantidad_planeada
        FROM content WHERE id_order = v_order_id AND upc = p_upc;

        SELECT COUNT(*) INTO v_cantidad_actual
        FROM registration WHERE order_id = v_order_id AND upc = p_upc AND status = 'Surtido';
    ELSE
        -- MODO SUGERIDO: Validamos solo lo asignado a esta caja específica
        SELECT IFNULL(SUM(amount), 0) INTO v_cantidad_planeada
        FROM content WHERE id_pedido_caja = p_id_pedido_caja AND upc = p_upc;

        SELECT COUNT(*) INTO v_cantidad_actual
        FROM registration WHERE id_pedido_caja = p_id_pedido_caja AND upc = p_upc AND status = 'Surtido';
    END IF;

    -- Respuestas para Python
    IF v_cantidad_planeada = 0 THEN
        SELECT 0 AS resultado, 'El producto no pertenece a este pedido o a esta caja específica.' AS mensaje;
    ELSEIF (v_cantidad_actual + p_cantidad_solicitada) <= v_cantidad_planeada THEN
        SELECT 1 AS resultado, 'OK' AS mensaje;
    ELSE
        SELECT 2 AS resultado, CONCAT('Límite excedido. Solo faltan ', (v_cantidad_planeada - v_cantidad_actual), ' pieza(s) de este producto.') AS mensaje;
    END IF;
END