CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_buscar_pedido_orden_surtido_pdf`(
    IN p_orden_surtido INT
)
BEGIN
    SELECT 
        c.*,
        op.nombre AS operador_nombre,
        op.apellido as operador_apellido
    FROM orders c
    LEFT JOIN operadores op ON c.id_operador = op.id
    WHERE c.orden_surtido = p_orden_surtido;
END