-- Correo del vendedor activo del cliente del pedido (ignora ceros a la izquierda).
CREATE PROCEDURE `sp_obtener_correo_vendedor_pedido`(IN p_order_id INT)
BEGIN
    SELECT cv.correo_vendedor
    FROM orders o
    JOIN correos_vendedores cv
      ON TRIM(LEADING '0' FROM TRIM(o.numero_cliente)) = TRIM(LEADING '0' FROM TRIM(cv.numero_cliente))
    WHERE o.id = p_order_id
      AND cv.activo = 1
    LIMIT 1;
END