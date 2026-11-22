CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_admin_reporte_fotos`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT
)
BEGIN
    SELECT 
        CONCAT(o.nombre, ' ', o.apellido) AS operador,

        COALESCE(SUM(CASE WHEN e.tipo = 'ANTES_PESO' THEN 1 ELSE 0 END),0) AS fotos_antes,
        COALESCE(SUM(CASE WHEN e.tipo = 'DESPUES_PESO' THEN 1 ELSE 0 END),0) AS fotos_despues,

        COALESCE(COUNT(e.id),0) AS total_fotos,

        ROUND(
            COALESCE(SUM(CASE WHEN e.tipo = 'ANTES_PESO' THEN 1 ELSE 0 END),0) /
            NULLIF(COALESCE(SUM(CASE WHEN e.tipo = 'DESPUES_PESO' THEN 1 ELSE 0 END),0), 0)
        , 2) AS ratio_antes_despues

    FROM operadores o
    LEFT JOIN evidencias_pedido e 
        ON o.id = e.id_operador
        AND e.fecha >= p_fecha_inicio
        AND e.fecha <= p_fecha_fin

    WHERE (p_operador_id = 0 OR o.id = p_operador_id)

    GROUP BY o.id
    ORDER BY total_fotos DESC;
END