CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_buscar_pedido_orden_surtido`(in p_orden_surtido int)
BEGIN
	if p_orden_surtido is NULL Then 
		SIGNAL SQLSTATE '45000' set MESSAGE_TEXT	= "Se requiere un ID o la Referencia o el Orden de surtido";
	END IF;
    if exists (select orden_surtido from orders where orden_surtido = p_orden_surtido) then
		select * from orders where orden_surtido = p_orden_surtido;
	else
		SIGNAL SQLSTATE '45000' set MESSAGE_TEXT	= "Pedido no encontrado con la orden de surtido proporcionado";
	end if;
END

# Se busca un pedido por medio de la orden de surtido y así saber la información del pedido