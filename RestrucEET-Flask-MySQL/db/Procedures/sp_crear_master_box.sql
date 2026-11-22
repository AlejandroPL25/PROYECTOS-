CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_crear_master_box`(IN p_order_id INT, IN p_description TEXT)
BEGIN
    INSERT INTO master_boxes (id_order, description) VALUES (p_order_id, p_description);
    SELECT LAST_INSERT_ID() as last_id;
END