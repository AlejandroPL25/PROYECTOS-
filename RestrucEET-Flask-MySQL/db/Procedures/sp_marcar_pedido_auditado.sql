-- Marca un pedido como auditado.
CREATE PROCEDURE `sp_marcar_pedido_auditado`(IN p_order_id INT, IN p_auditor VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE orders
    SET auditado = 1,
        auditor_nombre = p_auditor
    WHERE id = p_order_id;
END