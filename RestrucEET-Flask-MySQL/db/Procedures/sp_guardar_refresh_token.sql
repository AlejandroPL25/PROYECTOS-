CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_guardar_refresh_token`(
    IN p_user_type VARCHAR(20),
    IN p_user_id INT,
    IN p_refresh_token VARCHAR(500),
    IN p_expires DATETIME
)
BEGIN
    INSERT INTO api_tokens (user_type, user_id, refresh_token, expires_at)
    VALUES (p_user_type, p_user_id, p_refresh_token, p_expires)
    ON DUPLICATE KEY UPDATE
        refresh_token = p_refresh_token,
        expires_at = p_expires,
        updated_at = CURRENT_TIMESTAMP;
END