CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_caja_para_pesaje`(
	IN p_id_order INT
)
BEGIN
    -- 1. Intentamos buscar cajas que SI TENGAN productos (registrations)
    -- y que estén en estado ABIERTA o CERRADA.
    SELECT pcs.*, cc.largo, cc.ancho, cc.alto 
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_caja_master = cc.id
    WHERE pcs.id_order = p_id_order 
      AND pcs.estado IN ('CERRADA', 'ABIERTA')
      -- Condición clave: Solo cajas que tengan al menos 1 producto registrado
      AND EXISTS (SELECT 1 FROM registration WHERE id_pedido_caja = pcs.id)
    ORDER BY FIELD(pcs.estado, 'CERRADA', 'ABIERTA'), pcs.numero_caja ASC 
    LIMIT 1;
END