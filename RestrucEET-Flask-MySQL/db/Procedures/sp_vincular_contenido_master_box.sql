CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_vincular_contenido_master_box`(IN p_id_caja_master INT, IN p_id_content INT)
BEGIN
    UPDATE content SET id_caja_master = p_id_caja_master WHERE id = p_id_content;
END