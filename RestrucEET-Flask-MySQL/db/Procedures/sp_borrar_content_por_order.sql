CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_borrar_content_por_order`( IN p_order_id INT)
BEGIN
    DELETE FROM content WHERE id_order = p_order_id;
END