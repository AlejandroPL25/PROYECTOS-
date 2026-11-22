CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_registrar_modificacion_auditoria`(
    IN p_order_id INT,
    IN p_id_admin INT,
    IN p_motivo VARCHAR(255)
)
BEGIN
    DECLARE v_id_auditoria INT;

    -- 1. Creamos el registro del evento
    INSERT INTO auditorias_modificaciones (order_id, id_admin, motivo)
    VALUES (p_order_id, p_id_admin, p_motivo);

    -- Obtenemos el ID que se acaba de crear
    SET v_id_auditoria = LAST_INSERT_ID();

    -- 2. Tomamos la "fotografía" copiando los datos actuales de 'content'
    INSERT INTO content_historico (id_auditoria, id_order, product_sku, description, amount_original)
    SELECT v_id_auditoria, id_order, product_sku, description, amount
    FROM content
    WHERE id_order = p_order_id;

    -- Devolvemos el ID de la auditoría por si el backend lo necesita
    SELECT v_id_auditoria AS id_auditoria;
END