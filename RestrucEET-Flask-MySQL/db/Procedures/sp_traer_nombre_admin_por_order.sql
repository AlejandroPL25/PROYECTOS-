CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_traer_nombre_admin_por_order`(in p_order_id int)
BEGIN
SELECT
        so.order_id,
        a.nombre AS admin_nombre,
		a.apellido AS admin_apellido
    FROM solicitudes_autorizacion so
    LEFT JOIN administradores a ON so.autorizado_por = a.id
    WHERE so.order_id = p_order_id;
END