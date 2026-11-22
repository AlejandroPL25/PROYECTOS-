CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_autorizar_resurtido_admin`(
    IN p_order_id INT,
    IN p_autorizado_flag INT,     
    IN p_autorizado_por VARCHAR(100),
    IN p_comentario TEXT
)
BEGIN
    INSERT INTO autorizaciones_resurtido (
        order_id,
        autorizado,
        autorizado_por,
        comentario,
        fecha_autorizacion
    )
    VALUES (
        p_order_id,
        CASE 
            WHEN p_autorizado_flag = 1 THEN 'autorizado'
            ELSE 'no_autorizado'
        END,
        p_autorizado_por,
        p_comentario,
        current_timestamp()
    );
END