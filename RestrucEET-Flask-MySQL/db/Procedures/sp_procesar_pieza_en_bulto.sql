CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_procesar_pieza_en_bulto`(
    IN p_id_content INT,
    IN p_master_id INT,
    IN p_id_bulto INT
)
BEGIN
    -- Simplemente vinculamos el registro existente a la caja y bulto
    UPDATE content 
    SET id_caja_master = p_master_id, 
        id_pedido_caja = p_id_bulto 
    WHERE id = p_id_content;
END