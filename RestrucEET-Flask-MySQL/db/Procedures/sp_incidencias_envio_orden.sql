-- Incidencias de envío (texto) unidas con sus fotos.
CREATE PROCEDURE `sp_incidencias_envio_orden`(IN p_order_id INT)
BEGIN
    -- COLLATE explícito: ambas tablas pueden tener intercalaciones distintas
    SELECT descripcion COLLATE utf8mb4_general_ci AS descripcion,
           ruta_archivo COLLATE utf8mb4_general_ci AS ruta_archivo,
           DATE_FORMAT(created_at, '%d/%m/%Y %h:%i %p') AS fecha
    FROM envios_incidencias
    WHERE order_id = p_order_id

    UNION ALL

    SELECT NULL AS descripcion,
           ruta_archivo COLLATE utf8mb4_general_ci AS ruta_archivo,
           DATE_FORMAT(fecha, '%d/%m/%Y %h:%i %p') AS fecha
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND UPPER(tipo) LIKE '%INCIDENCIA%'

    ORDER BY fecha DESC;
END