CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_mostrar_contenido_pedido`(in p_orden_surtido int)
BEGIN
	if p_orden_surtido is null then
		signal sqlstate '45000' set message_text = 
        "Se requieren todos los campos para agregar un nuevo producto a la base de datos";
	end if;

	if exists (select orden_surtido from content where orden_surtido = p_orden_surtido) then	
        select id_caja_master, id_pedido_caja, product_sku, `description`, amount from content
        where orden_surtido = p_orden_surtido
        ORDER BY CAST(id_pedido_caja AS UNSIGNED) ASC;
	else 
		SIGNAL SQLSTATE '45000' set MESSAGE_TEXT	= "Pedido no encontrado con la orden de surtido proporcionado";
	end if;
END