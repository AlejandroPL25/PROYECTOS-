CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_verificar_solicitud_aprobada`(
    IN p_order_id INT
)
BEGIN
    SELECT tipo_permiso 
    FROM autorizaciones_resurtido 
    WHERE order_id = p_order_id AND autorizado = 'autorizado'
    LIMIT 1;
END