-- Cajas hijas de un pallet/contenedor.
CREATE PROCEDURE `sp_listar_cajas_hijas`(IN p_parent_id INT)
BEGIN
    SELECT id, numero_caja
    FROM pedido_cajas_surtido
    WHERE parent_bulto_id = p_parent_id
    ORDER BY numero_caja;
END