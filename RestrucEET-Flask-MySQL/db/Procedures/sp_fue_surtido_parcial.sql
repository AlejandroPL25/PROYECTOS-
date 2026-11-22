CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_fue_surtido_parcial`(
    IN p_order_id INT
)
BEGIN
    IF EXISTS (
        SELECT 1 
        FROM order_incidencias 
        WHERE order_id = p_order_id 
        AND tipo <> 'Cancelacion Cliente'
        LIMIT 1
    )
    OR EXISTS (
        SELECT 1 
        FROM product_incidencias 
        WHERE order_id = p_order_id 
        AND tipo <> 'Cancelacion Cliente'
        LIMIT 1
    ) THEN
        SELECT 1 AS resultado;
    ELSE
        SELECT 0 AS resultado;
    END IF;
END