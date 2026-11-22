-- Acumula segundos de pausa en el cronómetro del pedido.
CREATE PROCEDURE `sp_sumar_tiempo_pausado`(IN p_order_id INT, IN p_segundos INT)
BEGIN
    UPDATE orders
    SET tiempo_pausado_segundos = tiempo_pausado_segundos + p_segundos
    WHERE id = p_order_id;
END