CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_refresh_token`(
    IN p_user_type VARCHAR(20),
    IN p_user_id INT
)
BEGIN
    SELECT refresh_token, expires_at
    FROM api_tokens
    WHERE user_type = p_user_type
    AND user_id = p_user_id;
END