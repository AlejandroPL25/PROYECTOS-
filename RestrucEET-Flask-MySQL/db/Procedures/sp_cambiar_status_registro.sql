CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_cambiar_status_registro`(
	in p_series_code varchar(13),
    in p_status_pos int
)
BEGIN
	DECLARE v_status ENUM('Surtido', 'No surtido');
        
	IF p_series_code and p_status_pos IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Se requieren todos los campos para registrar la serie';
    END IF;
    
    CASE p_status_pos
        WHEN 1 THEN SET v_status = 'Surtido';
        WHEN 2 THEN SET v_status = 'No surtido';
        ELSE
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Estatus inválido';
    END CASE;
    
    update registration 
	set status = p_status_pos
	where series_code = p_series_code;
END