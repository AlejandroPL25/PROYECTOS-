CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_traer_evidencias_pdf_despues`(
    IN p_order_id INT
)
BEGIN
    SELECT ruta_archivo
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND tipo = 'DESPUES_PESO';
END