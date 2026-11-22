CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_obtener_datos_envio`(
    IN p_orden_surtido INT,
    IN p_operador_id INT
)
BEGIN
    SELECT
        ch.id AS chofer_id,

        -- Nombre de la unidad con formato amigable
        CASE e.unidad_transporte
            WHEN 'super_duty' THEN 'Super Duty'
            WHEN 'nissan_np300' THEN 'Nissan NP300'
            WHEN 'march_operaciones' THEN 'March Operaciones'
            WHEN 'march_administracion' THEN 'March Administración'
            WHEN 'camion_internacional' THEN 'Camión Internacional'
            ELSE REPLACE(e.unidad_transporte, '_', ' ')
        END AS unidad_transporte,

        -- Datos del Chofer
        ch.nombre AS chofer_nombre,
        ch.apellido AS chofer_apellido,

        -- Datos de los Auxiliares
        a1.nombre AS aux1_nombre,
        a1.apellido AS aux1_apellido,

        a2.nombre AS aux2_nombre,
        a2.apellido AS aux2_apellido,

        a3.nombre AS aux3_nombre,
        a3.apellido AS aux3_apellido

    FROM envios e
    LEFT JOIN operadores ch
        ON e.operador_id = ch.id
    LEFT JOIN operadores a1
        ON e.auxiliar1_id = a1.id
    LEFT JOIN operadores a2
        ON e.auxiliar2_id = a2.id
    LEFT JOIN operadores a3
        ON e.auxiliar3_id = a3.id
    WHERE e.orden_surtido = p_orden_surtido
      AND e.operador_id = p_operador_id
    LIMIT 1;
END