CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_solicitud_pendiente`(
    IN p_order_id INT
)
BEGIN
    SELECT id 
    FROM solicitudes_autorizacion 
    WHERE order_id = p_order_id 
      AND estado = 'Pendiente' 
    ORDER BY id DESC 
    LIMIT 1;
END