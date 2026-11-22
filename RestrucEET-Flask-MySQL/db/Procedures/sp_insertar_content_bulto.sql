CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_insertar_content_bulto`(   
	IN p_orden_surtido VARCHAR(50),
    IN p_master_id INT,
    IN p_order_id INT,
    IN p_sku VARCHAR(50),
    IN p_upc VARCHAR(50),
    IN p_descripcion VARCHAR(255),
    IN p_cantidad INT,
    IN p_bulto_id INT)
BEGIN
    INSERT INTO content
        (orden_surtido, id_caja_master, id_order, product_sku, upc, description, amount, id_pedido_caja)
    VALUES
        (p_orden_surtido, p_master_id, p_order_id, p_sku, p_upc, p_descripcion, p_cantidad, p_bulto_id);
END