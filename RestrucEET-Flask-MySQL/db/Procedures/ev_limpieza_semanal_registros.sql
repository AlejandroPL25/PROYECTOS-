DELIMITER //

CREATE EVENT ev_limpieza_semanal_registros
ON SCHEDULE EVERY 1 DAY STARTS '2026-07-16 03:00:00'
ON COMPLETION PRESERVE ENABLE 
DO BEGIN
    -- Borra permanentemente los registros con más de 1 semana de antigüedad
    DELETE FROM registration_historico 
    WHERE fecha_eliminacion < DATE_SUB(NOW(), INTERVAL 1 WEEK);
END //

DELIMITER ;