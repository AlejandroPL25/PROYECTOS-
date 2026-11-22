CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_Obtener_Estado_PorOrden`(IN p_orden_surtido INT)
BEGIN
    SELECT 
		TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(direccion_envio, ',', -3), ',', 1)) AS ciudad,
        TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(direccion_envio, ',', -2), ',', 1)) AS estado
    FROM orders
    WHERE orden_surtido = p_orden_surtido
    LIMIT 1;
END