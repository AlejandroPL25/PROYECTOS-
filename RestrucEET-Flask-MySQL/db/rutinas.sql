-- =====================================================================
-- Procedimientos almacenados, triggers y eventos.
-- Generado a partir de db/Procedures/ (un archivo por rutina).
--   mysql --default-character-set=utf8mb4 -u <usuario> -p <base> < db/rutinas.sql
-- Requiere MySQL 8.0+ (JSON_TABLE).
-- =====================================================================

SET NAMES utf8mb4;

-- sp_Obtener_Estado_PorOrden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_Obtener_Estado_PorOrden`$$
CREATE PROCEDURE `sp_Obtener_Estado_PorOrden`(IN p_orden_surtido INT)
BEGIN
    SELECT 
		TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(direccion_envio, ',', -3), ',', 1)) AS ciudad,
        TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(direccion_envio, ',', -2), ',', 1)) AS estado
    FROM orders
    WHERE orden_surtido = p_orden_surtido
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_actualizar_catalogo_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_actualizar_catalogo_caja`$$
CREATE PROCEDURE `sp_actualizar_catalogo_caja`(
    IN p_id_pedido_caja INT,
    IN p_id_catalogo_caja INT,
    IN p_es_pallet BOOLEAN
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_es_pallet_actual BOOLEAN;
    DECLARE v_parent_bulto_id INT;
    DECLARE v_nuevo_numero INT;

    -- 1. Revisar qué tipo de contenedor es actualmente, y si ya tiene padre
    SELECT id_order, es_pallet, parent_bulto_id 
      INTO v_order_id, v_es_pallet_actual, v_parent_bulto_id
    FROM pedido_cajas_surtido 
    WHERE id = p_id_pedido_caja;

    -- BLINDAJE: una unidad que ya es hija de un pallet JAMÁS puede
    -- convertirse en pallet. Evita el pallet-dentro-de-pallet.
    IF v_parent_bulto_id IS NOT NULL AND p_es_pallet = 1 THEN

        SELECT 'ERROR' AS resultado, 
               'Esta unidad ya pertenece a un pallet; no puede convertirse en otro pallet.' AS mensaje;

    ELSE
        -- 2. MAGIA: Solo recalcular el número si el operador cambió el tipo
        IF v_es_pallet_actual != p_es_pallet THEN

            SELECT IFNULL(MAX(numero_caja), 0) + 1 INTO v_nuevo_numero
            FROM pedido_cajas_surtido 
            WHERE id_order = v_order_id 
              AND es_pallet = p_es_pallet 
              AND id != p_id_pedido_caja;
              
            UPDATE pedido_cajas_surtido
            SET id_catalogo_caja = p_id_catalogo_caja,
                es_pallet = p_es_pallet,
                numero_caja = v_nuevo_numero
            WHERE id = p_id_pedido_caja;
            
        ELSE
            UPDATE pedido_cajas_surtido
            SET id_catalogo_caja = p_id_catalogo_caja,
                es_pallet = p_es_pallet
            WHERE id = p_id_pedido_caja;
        END IF;

        SELECT 'OK' AS resultado, NULL AS mensaje;
    END IF;
END
$$
DELIMITER ;

-- sp_actualizar_contrasena_admin.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_actualizar_contrasena_admin`$$
-- Guarda el hash de contraseña de un administrador.
CREATE PROCEDURE `sp_actualizar_contrasena_admin`(IN p_id INT, IN p_hash VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE administradores
    SET contrasena = p_hash
    WHERE id = p_id;
END
$$
DELIMITER ;

-- sp_actualizar_contrasena_operador.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_actualizar_contrasena_operador`$$
-- Guarda el hash de contraseña de un operador.
CREATE PROCEDURE `sp_actualizar_contrasena_operador`(IN p_id INT, IN p_hash VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE operadores
    SET contrasena = p_hash
    WHERE id = p_id;
END
$$
DELIMITER ;

-- sp_actualizar_operador.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_actualizar_operador`$$
CREATE PROCEDURE `sp_actualizar_operador`(
	in p_id_operador int, 
	in p_orden_surtido int)
BEGIN
	UPDATE orders
	SET
        id_operador = p_id_operador,
        -- Solo asigna la fecha si es la primera vez (si es NULL)
        started_at = IFNULL(started_at, NOW()),
        -- Cambia el estado a 'En curso' si estaba 'Pendiente'
        status = IF(status = 'Pendiente', 'En curso', status)
    -- Candado: un pedido en 'Surtiendo' solo existe para el tracking del
    -- cliente; el ERP todavía lo está surtiendo. Sin esta condición se le
    -- asignaría operador y se sellaría started_at sobre un pedido que aún no
    -- es empacable, ensuciando los tiempos del stepper.
    WHERE orden_surtido = p_orden_surtido AND status <> 'Surtiendo';
END
$$
DELIMITER ;

-- sp_actualizar_parent_bulto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_actualizar_parent_bulto`$$
CREATE PROCEDURE `sp_actualizar_parent_bulto`(    
	IN p_parent_id INT,
    IN p_bulto_id INT)
BEGIN
 UPDATE pedido_cajas_surtido 
    SET parent_bulto_id = p_parent_id
    WHERE id = p_bulto_id;
END
$$
DELIMITER ;

-- sp_actualizar_series_code.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_actualizar_series_code`$$
CREATE PROCEDURE `sp_actualizar_series_code`(
    IN old_series VARCHAR(30),
    IN new_series VARCHAR(30)
)
BEGIN
    DECLARE filas_afectadas INT;

    -- Actualizar el series_code
    UPDATE registration
    SET series_code = new_series
    WHERE series_code = old_series;

    -- Obtener el número de filas afectadas
    SET filas_afectadas = ROW_COUNT();

    -- Opcional: mostrar un mensaje
    IF filas_afectadas > 0 THEN
        SELECT CONCAT('Se actualizaron ', filas_afectadas, ' registro(s).') AS mensaje;
    ELSE
        SELECT 'No se encontró ningún registro con ese series_code.' AS mensaje;
    END IF;
END
$$
DELIMITER ;

-- sp_actualizar_tipo_caja_surtido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_actualizar_tipo_caja_surtido`$$
CREATE PROCEDURE `sp_actualizar_tipo_caja_surtido`(
    IN p_id_catalogo INT,
    IN p_id_pedido_caja INT
)
BEGIN
    UPDATE pedido_cajas_surtido 
    SET id_catalogo_caja = p_id_catalogo 
    WHERE id = p_id_pedido_caja;
END
$$
DELIMITER ;

-- sp_admin_buscar_pedidos_count.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_buscar_pedidos_count`$$
CREATE PROCEDURE `sp_admin_buscar_pedidos_count`(
    IN p_search_term VARCHAR(255),
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT COUNT(o.id) as total 
    FROM orders o
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
        AND (
            o.cliente LIKE p_search_term 
            OR o.orden_surtido LIKE p_search_term 
            OR o.referencia LIKE p_search_term
            OR o.id LIKE p_search_term
            OR o.status LIKE p_search_term
            OR IFNULL(o.started_at, '') LIKE p_search_term
            OR IFNULL(o.finished_at, '') LIKE p_search_term
        );
END
$$
DELIMITER ;

-- sp_admin_buscar_pedidos_resumen.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_buscar_pedidos_resumen`$$
CREATE PROCEDURE `sp_admin_buscar_pedidos_resumen`(
    IN p_search_term VARCHAR(255),
    IN p_limit INT,
    IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        o.id, 
        o.orden_surtido, 
        o.cliente, 
        o.referencia, 
        o.status, 
        o.fecha_pedido, 
        o.finished_at as final_surtido, 
        o.started_at AS inicio_surtido
    FROM orders o
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
        AND (
            o.cliente LIKE p_search_term 
            OR o.orden_surtido LIKE p_search_term 
            OR o.referencia LIKE p_search_term
            OR o.id LIKE p_search_term
            OR o.status LIKE p_search_term
            OR IFNULL(o.started_at, '') LIKE p_search_term
            OR IFNULL(o.finished_at, '') LIKE p_search_term
        )
    ORDER BY o.fecha_pedido DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_admin_detalle_incidencias_area.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_detalle_incidencias_area`$$
CREATE PROCEDURE `sp_admin_detalle_incidencias_area`(
    IN p_fecha_inicio DATETIME, 
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT, 
    IN p_etiqueta VARCHAR(255), 
    IN p_limit INT, IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT o.orden_surtido, inc.tipo, inc.descripcion, DATE_FORMAT(inc.created_at, '%d/%m/%Y %H:%i') as fecha,
           COUNT(*) OVER() AS total_registros
    FROM (
        SELECT id, order_id, area_responsable, tipo, descripcion, created_at FROM order_incidencias WHERE tipo <> 'Cancelacion Cliente'
        UNION ALL
        SELECT id, order_id, 'Almacén / Inventario' AS area_responsable, tipo, descripcion, created_at FROM product_incidencias WHERE tipo <> 'Cancelacion Cliente'
    ) inc
    JOIN orders o ON inc.order_id = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE inc.created_at >= p_fecha_inicio AND inc.created_at <= p_fecha_fin
      AND (p_operador_id = 0 OR o.id_operador = p_operador_id)
      AND IFNULL(NULLIF(TRIM(inc.area_responsable), ''), 'Sin Área Asignada') = p_etiqueta
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      -- FILTRO CLAVE: Validación del operador
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    ORDER BY inc.created_at DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_admin_detalle_incidencias_operador.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_detalle_incidencias_operador`$$
CREATE PROCEDURE `sp_admin_detalle_incidencias_operador`(
    IN p_fecha_inicio DATETIME, 
    IN p_fecha_fin DATETIME, 
    IN p_operador_id INT, 
    IN p_etiqueta VARCHAR(255), 
    IN p_limit INT, IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT o.orden_surtido, inc.tipo, inc.descripcion, DATE_FORMAT(inc.created_at, '%d/%m/%Y %H:%i') as fecha,
           COUNT(*) OVER() AS total_registros
    FROM (
        SELECT id, order_id, tipo, descripcion, created_at FROM order_incidencias WHERE tipo <> 'Cancelacion Cliente'
        UNION ALL
        SELECT id, order_id, tipo, descripcion, created_at FROM product_incidencias WHERE tipo <> 'Cancelacion Cliente'
    ) inc
    JOIN orders o ON inc.order_id = o.id
    JOIN operadores op ON o.id_operador = op.id
    WHERE inc.created_at >= p_fecha_inicio AND inc.created_at <= p_fecha_fin
      AND (p_operador_id = 0 OR op.id = p_operador_id)
      AND CONCAT(op.nombre, ' ', IFNULL(op.apellido, '')) = p_etiqueta
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    ORDER BY inc.created_at DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_admin_detalle_incidencias_tipo.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_detalle_incidencias_tipo`$$
CREATE PROCEDURE `sp_admin_detalle_incidencias_tipo`(
    IN p_fecha_inicio DATETIME, 
    IN p_fecha_fin DATETIME, 
    IN p_operador_id INT, 
    IN p_etiqueta VARCHAR(255), 
    IN p_limit INT, IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT o.orden_surtido, CONCAT(op.nombre, ' ', IFNULL(op.apellido, '')) AS operador, inc.descripcion, DATE_FORMAT(inc.created_at, '%d/%m/%Y %H:%i') as fecha,
           COUNT(*) OVER() AS total_registros
    FROM (
        SELECT id, order_id, tipo, descripcion, created_at FROM order_incidencias WHERE tipo <> 'Cancelacion Cliente'
        UNION ALL
        SELECT id, order_id, tipo, descripcion, created_at FROM product_incidencias WHERE tipo <> 'Cancelacion Cliente'
    ) inc
    JOIN orders o ON inc.order_id = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE inc.created_at >= p_fecha_inicio AND inc.created_at <= p_fecha_fin
      AND (p_operador_id = 0 OR o.id_operador = p_operador_id)
      AND UPPER(TRIM(inc.tipo)) = p_etiqueta
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      -- FILTRO CLAVE: Validación del operador
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    ORDER BY inc.created_at DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_admin_evidencias_contar.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_evidencias_contar`$$
-- Total de pedidos con fotos de empaque (paginación del panel de evidencias).
CREATE PROCEDURE `sp_admin_evidencias_contar`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_busqueda VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT COUNT(DISTINCT o.id) AS total
    FROM orders o
    JOIN evidencias_pedido ep ON o.id = ep.order_id
    WHERE ep.tipo IN ('ANTES_PESO', 'DESPUES_PESO')
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
      AND (p_busqueda IS NULL OR p_busqueda = ''
           OR o.orden_surtido LIKE CONCAT('%', p_busqueda, '%')
           OR o.id LIKE CONCAT('%', p_busqueda, '%'));
END
$$
DELIMITER ;

-- sp_admin_evidencias_listar.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_evidencias_listar`$$
-- Página de pedidos con fotos de empaque.
CREATE PROCEDURE `sp_admin_evidencias_listar`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_busqueda VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_limit INT, IN p_offset INT)
BEGIN
    SELECT o.id AS order_id, o.orden_surtido,
           MAX(ep.fecha) AS fecha_reciente, MIN(ep.id) AS portada_id
    FROM orders o
    JOIN evidencias_pedido ep ON o.id = ep.order_id
    WHERE ep.tipo IN ('ANTES_PESO', 'DESPUES_PESO')
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
      AND (p_busqueda IS NULL OR p_busqueda = ''
           OR o.orden_surtido LIKE CONCAT('%', p_busqueda, '%')
           OR o.id LIKE CONCAT('%', p_busqueda, '%'))
    GROUP BY o.id, o.orden_surtido
    ORDER BY fecha_reciente DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_admin_reporte_desglose_cajas.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_reporte_desglose_cajas`$$
CREATE PROCEDURE `sp_admin_reporte_desglose_cajas`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        CONCAT(op.nombre, ' ', IFNULL(op.apellido, '')) AS operador,
        SUM(CASE WHEN b.total_bultos = 1 THEN 1 ELSE 0 END) AS pedidos_1_bulto,
        SUM(CASE WHEN b.total_bultos BETWEEN 2 AND 3 THEN 1 ELSE 0 END) AS pedidos_2_3_bultos,
        SUM(CASE WHEN b.total_bultos >= 4 THEN 1 ELSE 0 END) AS pedidos_4_mas_bultos
    FROM orders o
    JOIN operadores op ON o.id_operador = op.id
    JOIN (
        SELECT id_order, COUNT(*) as total_bultos
        FROM pedido_cajas_surtido
        WHERE parent_bulto_id IS NULL AND estado != 'CANCELADO'
        GROUP BY id_order
    ) b ON o.id = b.id_order
    WHERE o.status IN ('Surtido', 'Enviado', 'Entregado')
      AND o.started_at >= p_fecha_inicio 
      AND o.finished_at <= p_fecha_fin
      AND (p_operador_id = 0 OR op.id = p_operador_id)
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    GROUP BY op.id;
END
$$
DELIMITER ;

-- sp_admin_reporte_fotos.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_reporte_fotos`$$
CREATE PROCEDURE `sp_admin_reporte_fotos`(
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
$$
DELIMITER ;

-- sp_admin_reporte_incidencias_area.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_reporte_incidencias_area`$$
CREATE PROCEDURE `sp_admin_reporte_incidencias_area`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        IFNULL(NULLIF(TRIM(inc.area_responsable), ''), 'Sin Área Asignada') AS area_responsable,
        COUNT(inc.id) AS total
    FROM (
        SELECT id, order_id, area_responsable, created_at FROM order_incidencias WHERE tipo <> 'Cancelacion Cliente'
        UNION ALL
        SELECT id, order_id, 'Almacén / Inventario' AS area_responsable, created_at FROM product_incidencias WHERE tipo <> 'Cancelacion Cliente'
    ) inc
    JOIN orders o ON inc.order_id = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE inc.created_at >= p_fecha_inicio 
      AND inc.created_at <= p_fecha_fin
      AND (p_operador_id = 0 OR o.id_operador = p_operador_id)
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      -- FILTRO CLAVE: Validación del operador
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    GROUP BY area_responsable
    ORDER BY total DESC;
END
$$
DELIMITER ;

-- sp_admin_reporte_incidencias_operador.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_reporte_incidencias_operador`$$
CREATE PROCEDURE `sp_admin_reporte_incidencias_operador`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        CONCAT(op.nombre, ' ', IFNULL(op.apellido, '')) AS operador,
        COUNT(inc.id) AS total_incidencias
    FROM (
        SELECT id, order_id, created_at FROM order_incidencias WHERE tipo <> 'Cancelacion Cliente'
        UNION ALL
        SELECT id, order_id, created_at FROM product_incidencias WHERE tipo <> 'Cancelacion Cliente'
    ) inc
    JOIN orders o ON inc.order_id = o.id
    JOIN operadores op ON o.id_operador = op.id
    WHERE inc.created_at >= p_fecha_inicio 
      AND inc.created_at <= p_fecha_fin
      AND (p_operador_id = 0 OR op.id = p_operador_id)
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    GROUP BY op.id
    ORDER BY total_incidencias DESC;
END
$$
DELIMITER ;

-- sp_admin_reporte_incidencias_tipo.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_reporte_incidencias_tipo`$$
CREATE PROCEDURE `sp_admin_reporte_incidencias_tipo`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        UPPER(TRIM(inc.tipo)) AS tipo_normalizado,
        COUNT(inc.id) AS total
    FROM (
        SELECT id, order_id, tipo, created_at FROM order_incidencias WHERE tipo <> 'Cancelacion Cliente'
        UNION ALL
        SELECT id, order_id, tipo, created_at FROM product_incidencias WHERE tipo <> 'Cancelacion Cliente'
    ) inc
    JOIN orders o ON inc.order_id = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE inc.created_at >= p_fecha_inicio 
      AND inc.created_at <= p_fecha_fin
      AND (p_operador_id = 0 OR o.id_operador = p_operador_id)
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      -- FILTRO CLAVE: Validación del operador
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    GROUP BY tipo_normalizado
    ORDER BY total DESC;
END
$$
DELIMITER ;

-- sp_admin_reporte_tiempo.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_reporte_tiempo`$$
CREATE PROCEDURE `sp_admin_reporte_tiempo`(
    IN p_fecha_inicio DATETIME,
    IN p_fecha_fin DATETIME,
    IN p_operador_id INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        CONCAT(op.nombre, ' ', IFNULL(op.apellido, '')) AS operador,
        ROUND(AVG(TIMESTAMPDIFF(SECOND, o.started_at, o.finished_at)) / 3600.0, 2) AS promedio_horas,
        COUNT(o.id) AS pedidos_completados
    FROM orders o
    JOIN operadores op ON o.id_operador = op.id
    WHERE o.status IN ('Surtido', 'Enviado', 'Entregado')
      AND o.started_at >= p_fecha_inicio 
      AND o.finished_at <= p_fecha_fin
      AND (p_operador_id = 0 OR op.id = p_operador_id)
      AND TIMESTAMPDIFF(HOUR, o.started_at, o.finished_at) <= 24
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS' OR UPPER(TRIM(IFNULL(op.sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    GROUP BY op.id;
END
$$
DELIMITER ;

-- sp_admin_ver_contenido_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_ver_contenido_pedido`$$
CREATE PROCEDURE `sp_admin_ver_contenido_pedido`(IN p_id INT)
BEGIN
    SELECT
        c.id_caja_master,
        c.product_sku,
        c.description,
        c.amount,
        pcs.numero_caja,  
        pcs.es_pallet     
    FROM content c
    LEFT JOIN pedido_cajas_surtido pcs ON c.id_pedido_caja = pcs.id
    WHERE c.id_order = p_id;
END
$$
DELIMITER ;

-- sp_admin_ver_pedido_detalle.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_ver_pedido_detalle`$$
CREATE PROCEDURE `sp_admin_ver_pedido_detalle`(IN p_id INT)
BEGIN
    SELECT
        o.id,
        o.cliente,
        o.referencia,
        o.orden_surtido,
        o.warehouse,
        o.fecha_pedido,
        o.fecha_entrega,
        o.direccion_envio,
        o.status,
        o.finished_at,
        o.started_at,
        o.id_operador,
        o.tiempo_pausado_segundos,
        o.auditado,             
        o.auditor_nombre,       
        op.nombre AS operador_nombre,
        op.apellido as operador_apellido,
        
        -- Aquí está la magia: Segundos totales menos los segundos pausados, convertido a formato de hora
        SEC_TO_TIME(
            TIMESTAMPDIFF(SECOND, o.started_at, o.finished_at) - IFNULL(o.tiempo_pausado_segundos, 0)
        ) AS duracion_total
        
    FROM orders o
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE o.id = p_id;
END
$$
DELIMITER ;

-- sp_admin_ver_pedidos_resumen.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_admin_ver_pedidos_resumen`$$
CREATE PROCEDURE `sp_admin_ver_pedidos_resumen`(
    IN p_limit INT,
    IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT
        o.id,
        o.orden_surtido,
        o.cliente,
        o.referencia,
        o.status,
        o.fecha_pedido,
        o.finished_at as final_surtido,
        o.started_at AS inicio_surtido
    FROM orders o
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    ORDER BY o.fecha_pedido DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_agregar_campo_factura.sql
DROP PROCEDURE IF EXISTS sp_agregar_campo_factura;

DELIMITER $$

CREATE PROCEDURE sp_agregar_campo_factura()
BEGIN
    -- Agrega columna factura a orders si no existe
    IF NOT EXISTS (
        SELECT 1
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME   = 'orders'
          AND COLUMN_NAME  = 'factura'
    ) THEN
        ALTER TABLE orders
            ADD COLUMN factura VARCHAR(20) NULL DEFAULT NULL
            AFTER referencia;
    END IF;
END$$

DELIMITER ;

-- Ejecutar inmediatamente
CALL sp_agregar_campo_factura();

-- sp_ajustar_cantidad_content.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_ajustar_cantidad_content`$$
-- Ajusta a la baja la cantidad de un renglón de contenido.
CREATE PROCEDURE `sp_ajustar_cantidad_content`(IN p_content_id INT, IN p_cantidad INT)
BEGIN
    -- Solo permite bajar la cantidad (auditoría): nunca la aumenta.
    UPDATE content
    SET amount = LEAST(p_cantidad, amount)
    WHERE id = p_content_id;
END
$$
DELIMITER ;

-- sp_ajustar_content_caja_libre.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_ajustar_content_caja_libre`$$
CREATE PROCEDURE `sp_ajustar_content_caja_libre`(
    IN p_id_caja_anterior INT,
    IN p_id_caja_nueva INT
)
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE v_id_content INT;
    DECLARE v_upc VARCHAR(50);
    DECLARE v_amount_planeado INT;
    DECLARE v_amount_escaneado INT;
    DECLARE v_diferencia INT;
    
    -- Cursor para recorrer todos los productos planeados en la caja anterior
    DECLARE cur CURSOR FOR 
        SELECT id, upc, amount 
        FROM content 
        WHERE id_pedido_caja = p_id_caja_anterior;
        
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;
    
    OPEN cur;
    
    read_loop: LOOP
        FETCH cur INTO v_id_content, v_upc, v_amount_planeado;
        IF done THEN
            LEAVE read_loop;
        END IF;
        
        -- Verificamos en la tabla registration cuántos se escanearon realmente en esa caja
        SELECT COUNT(*) INTO v_amount_escaneado 
        FROM registration 
        WHERE id_pedido_caja = p_id_caja_anterior AND upc = v_upc AND status = 'Surtido';
        
        -- Calcular cuántas piezas faltaron por meter de este UPC
        SET v_diferencia = v_amount_planeado - v_amount_escaneado;
        
        -- Si sobraron piezas, dejamos lo escaneado en la caja vieja y pasamos el resto a la nueva
        IF v_diferencia > 0 THEN
            -- 1. Actualizar la caja vieja con lo que REALMENTE se empacó
            UPDATE content 
            SET amount = v_amount_escaneado 
            WHERE id = v_id_content;
            
            -- 2. CORRECCIÓN: Crear las filas para la CAJA NUEVA usando product_sku y description
            INSERT INTO content (id_order, orden_surtido, id_caja_master, id_pedido_caja, product_sku, upc, description, amount)
            SELECT id_order, orden_surtido, id_caja_master, p_id_caja_nueva, product_sku, upc, description, v_diferencia
            FROM content
            WHERE id = v_id_content;
        END IF;
    END LOOP;
    
    CLOSE cur;
    
    -- Limpieza: Si no empacaste NINGUNA pieza de un UPC en la caja anterior, eliminamos el registro para evitar filas con amount = 0
    DELETE FROM content WHERE id_pedido_caja = p_id_caja_anterior AND amount = 0;
    
END
$$
DELIMITER ;

-- sp_aprobar_solicitud_status.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_aprobar_solicitud_status`$$
CREATE PROCEDURE `sp_aprobar_solicitud_status`(
    IN p_solicitud_id INT,
    IN p_admin_id INT,
    IN p_tipo_decision VARCHAR(50),
    IN p_comentario TEXT -- 1. Agregar este parámetro
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_nuevo_status_id INT;
    DECLARE v_nombre_admin VARCHAR(100);

    -- Obtener nombre del admin para guardarlo como texto si es necesario
    SELECT CONCAT(nombre, ' ', apellido) INTO v_nombre_admin FROM administradores WHERE id = p_admin_id;

    SELECT order_id, status_solicitado INTO v_order_id, v_nuevo_status_id 
    FROM solicitudes_autorizacion 
    WHERE id = p_solicitud_id;

    IF v_order_id IS NOT NULL THEN
        -- Actualizar la solicitud con el comentario
        UPDATE solicitudes_autorizacion 
        SET estado = 'Aprobado', 
            autorizado_por = p_admin_id, 
            fecha_autorizacion = NOW(),
            motivo = CONCAT(motivo, ' | Admin: ', p_comentario) -- Opcional: guardar comentario aquí
        WHERE id = p_solicitud_id;

        -- Actualizar tabla de autorizaciones_resurtido (AQUÍ ES DONDE FALTABA)
        DELETE FROM autorizaciones_resurtido WHERE order_id = v_order_id;
        INSERT INTO autorizaciones_resurtido (order_id, autorizado, tipo_permiso, autorizado_por, comentario) 
        VALUES (v_order_id, 'autorizado', p_tipo_decision, v_nombre_admin, p_comentario);
    END IF;
END
$$
DELIMITER ;

-- sp_archivar_y_borrar_registros.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_archivar_y_borrar_registros`$$
CREATE PROCEDURE `sp_archivar_y_borrar_registros`(IN p_order_id INT)
BEGIN
    DECLARE v_lote_id VARCHAR(50);
    SET v_lote_id = UUID(); -- Generador del ID único para este borrado
    
    START TRANSACTION;

    -- A) COPIAR: Respaldamos los registros de series
    INSERT INTO registration_historico (
        id_original, order_id, id_pedido_caja, id_lote_borrado, upc, series_code, status, created_at
    )
    SELECT 
        id, order_id, id_pedido_caja, v_lote_id, upc, series_code, status, created_at
    FROM registration
    WHERE order_id = p_order_id;

    -- B) CORTAR SERIES: Liberamos los números de serie
    DELETE FROM registration 
    WHERE order_id = p_order_id;

    -- C) LIMPIAR HIJOS SIN CASCADE: Borramos las cajas surtidas asociadas a las cajas maestras
    DELETE pcs 
    FROM pedido_cajas_surtido pcs
    INNER JOIN master_boxes mb ON pcs.id_caja_master = mb.id
    WHERE mb.id_order = p_order_id;

    -- D) LIMPIAR CAJAS MAESTRAS
    DELETE FROM master_boxes 
    WHERE id_order = p_order_id;

    -- E) LIMPIAR PADRE: Borramos el pedido principal
    DELETE FROM orders 
    WHERE id = p_order_id;

    COMMIT;
END
$$
DELIMITER ;

-- sp_asignar_guia_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_asignar_guia_caja`$$
-- Vincula una caja/pallet con una guía de paquetería.
CREATE PROCEDURE `sp_asignar_guia_caja`(IN p_id_caja INT, IN p_guia VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE pedido_cajas_surtido
    SET guia_asignada = p_guia
    WHERE id = p_id_caja;
END
$$
DELIMITER ;

-- sp_asignar_paqueteria.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_asignar_paqueteria`$$
CREATE PROCEDURE `sp_asignar_paqueteria`(
    IN p_orden_surtido INT,
    IN p_paqueteria VARCHAR(50),
    IN p_operador_id INT,
    IN p_unidad_transporte VARCHAR(100),
    IN p_auxiliar1_id INT,
    IN p_auxiliar2_id INT,
    IN p_auxiliar3_id INT,
    IN p_guia VARCHAR(50),
    IN p_asignado_por INT 
)
BEGIN
    -- Insertamos el nuevo registro incluyendo el ID de quien asigna
    INSERT INTO envios (
        orden_surtido, paqueteria, operador_id, unidad_transporte, 
        guia, auxiliar1_id, auxiliar2_id, auxiliar3_id, asignado_por
    )
    VALUES (
        p_orden_surtido, p_paqueteria, p_operador_id, p_unidad_transporte, 
        p_guia, p_auxiliar1_id, p_auxiliar2_id, p_auxiliar3_id, p_asignado_por
    );

    -- Cambiamos automáticamente el status de la orden a 'Enviado'
    UPDATE orders 
    SET status = 'Enviado' 
    WHERE orden_surtido = p_orden_surtido 
      AND status = 'Surtido';
END
$$
DELIMITER ;

-- sp_asistente_consultar_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_asistente_consultar_pedido`$$
-- Estado detallado de un pedido para el asistente de ayuda (respeta la sucursal).
CREATE PROCEDURE `sp_asistente_consultar_pedido`(IN p_orden_surtido VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    -- Radiografía de un pedido para que el asistente explique en qué paso va y qué falta.
    -- Respeta la misma regla de sucursal que el resto del sistema.
    SELECT o.id, o.orden_surtido, o.cliente, o.referencia, o.status, o.auditado, o.tipo_origen,
           o.grupo_almacen, o.fecha_pedido, o.started_at, o.finished_at, o.fecha_entrega,
           CONCAT_WS(' ', op.nombre, op.apellido) AS empacador,
           (SELECT IFNULL(SUM(c.amount), 0) FROM content c WHERE c.id_order = o.id) AS piezas_totales,
           (SELECT COUNT(*) FROM registration r
             WHERE r.order_id = o.id AND r.status = 'Surtido') AS piezas_escaneadas,
           (SELECT COUNT(*) FROM pedido_cajas_surtido p WHERE p.id_order = o.id) AS cajas_total,
           (SELECT COUNT(*) FROM pedido_cajas_surtido p
             WHERE p.id_order = o.id AND p.estado IN ('ABIERTA', 'PENDIENTE')
               AND p.total_esperado > 0) AS cajas_abiertas,
           (SELECT COUNT(*) FROM pedido_cajas_surtido p
             WHERE p.id_order = o.id AND p.estado <> 'VALIDADA'
               AND EXISTS (SELECT 1 FROM registration r WHERE r.id_pedido_caja = p.id)) AS cajas_sin_validar_peso,
           (SELECT COUNT(*) FROM evidencias_pedido e
             WHERE e.order_id = o.id AND e.tipo = 'ANTES_PESO') AS fotos_antes,
           (SELECT COUNT(*) FROM evidencias_pedido e
             WHERE e.order_id = o.id AND e.tipo = 'DESPUES_PESO') AS fotos_despues,
           (SELECT COUNT(*) FROM solicitudes_autorizacion s
             WHERE s.order_id = o.id AND s.estado = 'Pendiente') AS solicitudes_pendientes,
           (SELECT COUNT(*) FROM order_incidencias i WHERE i.order_id = o.id) AS incidencias,
           (SELECT e.paqueteria FROM envios e WHERE e.orden_surtido = o.orden_surtido LIMIT 1) AS paqueteria
    FROM orders o
    LEFT JOIN operadores op ON op.id = o.id_operador
    WHERE o.orden_surtido = p_orden_surtido
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_asistente_listar_consultas.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_asistente_listar_consultas`$$
-- Últimas preguntas hechas al asistente, para detectar dudas frecuentes.
CREATE PROCEDURE `sp_asistente_listar_consultas`(IN p_limit INT)
BEGIN
    SELECT a.id, a.tipo_usuario, a.rol, a.pagina, a.pregunta, a.herramientas, a.exito, a.created_at,
           CASE a.tipo_usuario
               WHEN 'admin' THEN (SELECT CONCAT_WS(' ', ad.nombre, ad.apellido)
                                  FROM administradores ad WHERE ad.id = a.usuario_id)
               ELSE (SELECT CONCAT_WS(' ', op.nombre, op.apellido)
                     FROM operadores op WHERE op.id = a.usuario_id)
           END AS usuario
    FROM asistente_consultas a
    ORDER BY a.created_at DESC, a.id DESC
    LIMIT p_limit;
END
$$
DELIMITER ;

-- sp_asistente_registrar_consulta.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_asistente_registrar_consulta`$$
-- Guarda cada pregunta hecha al asistente (bitácora).
CREATE PROCEDURE `sp_asistente_registrar_consulta`(IN p_tipo_usuario VARCHAR(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_usuario_id INT, IN p_rol VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_pagina VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_pregunta TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_herramientas VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_tokens_entrada INT, IN p_tokens_salida INT, IN p_exito TINYINT)
BEGIN
    INSERT INTO asistente_consultas (tipo_usuario, usuario_id, rol, pagina, pregunta, herramientas,
                                     tokens_entrada, tokens_salida, exito)
    VALUES (p_tipo_usuario, p_usuario_id, p_rol, LEFT(p_pagina, 255), p_pregunta, p_herramientas,
            p_tokens_entrada, p_tokens_salida, p_exito);
END
$$
DELIMITER ;

-- sp_asistente_resumen_estatus.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_asistente_resumen_estatus`$$
-- Resumen de pedidos por estatus y solicitudes pendientes de una sucursal.
CREATE PROCEDURE `sp_asistente_resumen_estatus`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    -- Panorama de la operación para administradores: pedidos por estatus y solicitudes pendientes.
    SELECT CAST(o.status AS CHAR) AS concepto, COUNT(*) AS total
    FROM orders o
    WHERE (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
    GROUP BY o.status

    UNION ALL

    SELECT 'Solicitudes pendientes de autorizar' AS concepto, COUNT(*) AS total
    FROM solicitudes_autorizacion s
    JOIN orders o ON o.id = s.order_id
    WHERE s.estado = 'Pendiente'
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(o.grupo_almacen, '')) <> 'ALMACENES MEXICO')
      );
END
$$
DELIMITER ;

-- sp_autorizar_resurtido_admin.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_autorizar_resurtido_admin`$$
CREATE PROCEDURE `sp_autorizar_resurtido_admin`(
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
$$
DELIMITER ;

-- sp_borrar_content_por_order.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_borrar_content_por_order`$$
CREATE PROCEDURE `sp_borrar_content_por_order`( IN p_order_id INT)
BEGIN
    DELETE FROM content WHERE id_order = p_order_id;
END
$$
DELIMITER ;

-- sp_borrar_pedido_id_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_borrar_pedido_id_pedido`$$
CREATE PROCEDURE `sp_borrar_pedido_id_pedido`(
	in p_id int
)
BEGIN
	SET FOREIGN_KEY_CHECKS = 0;
		delete from orders 
		where id = p_id;
	SET FOREIGN_KEY_CHECKS = 1;
END
$$
DELIMITER ;

-- sp_borrar_registros_id_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_borrar_registros_id_pedido`$$
CREATE PROCEDURE `sp_borrar_registros_id_pedido`(
	in p_order_id int
)
BEGIN
	
    delete from registration 
    where order_id = p_order_id;
END
$$
DELIMITER ;

-- sp_buscar_guias_termino.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_buscar_guias_termino`$$
-- Guías que coinciden por orden, factura o número de guía.
CREATE PROCEDURE `sp_buscar_guias_termino`(IN p_termino VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT eg.guia, eg.factura, eg.orden_surtido, e.paqueteria
    FROM envios_guias eg
    INNER JOIN envios e ON e.orden_surtido = eg.orden_surtido
    WHERE eg.orden_surtido = p_termino
       OR eg.factura = p_termino COLLATE utf8mb4_general_ci
       OR eg.guia = p_termino COLLATE utf8mb4_general_ci
    ORDER BY eg.id;
END
$$
DELIMITER ;

-- sp_buscar_incidencias_paginado.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_buscar_incidencias_paginado`$$
CREATE PROCEDURE `sp_buscar_incidencias_paginado`(
    IN p_search_term VARCHAR(255),
    IN p_limit INT,
    IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        o.id,
        o.orden_surtido,
        o.cliente,
        DATE_FORMAT(o.fecha_pedido, '%d/%m/%Y %H:%i') AS fecha_pedido,
        COUNT(oi.id) AS total_incidencias,
        GROUP_CONCAT(DISTINCT oi.tipo SEPARATOR ', ') AS incidencias,
        GROUP_CONCAT(DISTINCT oi.area_responsable SEPARATOR ', ') AS areas_responsables
    FROM orders o
    INNER JOIN order_incidencias oi ON o.id = oi.order_id
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    GROUP BY 
        o.id, o.orden_surtido, o.cliente, o.fecha_pedido
    HAVING 
        o.orden_surtido LIKE p_search_term
        OR o.cliente LIKE p_search_term
        OR incidencias LIKE p_search_term
        OR areas_responsables LIKE p_search_term
    ORDER BY o.fecha_pedido DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_buscar_pedido_orden_surtido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_buscar_pedido_orden_surtido`$$
CREATE PROCEDURE `sp_buscar_pedido_orden_surtido`(in p_orden_surtido int)
BEGIN
	if p_orden_surtido is NULL Then 
		SIGNAL SQLSTATE '45000' set MESSAGE_TEXT	= "Se requiere un ID o la Referencia o el Orden de surtido";
	END IF;
    if exists (select orden_surtido from orders where orden_surtido = p_orden_surtido) then
		select * from orders where orden_surtido = p_orden_surtido;
	else
		SIGNAL SQLSTATE '45000' set MESSAGE_TEXT	= "Pedido no encontrado con la orden de surtido proporcionado";
	end if;
END

# Se busca un pedido por medio de la orden de surtido y así saber la información del pedido
$$
DELIMITER ;

-- sp_buscar_pedido_orden_surtido_pdf.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_buscar_pedido_orden_surtido_pdf`$$
CREATE PROCEDURE `sp_buscar_pedido_orden_surtido_pdf`(
    IN p_orden_surtido INT
)
BEGIN
    SELECT 
        c.*,
        op.nombre AS operador_nombre,
        op.apellido as operador_apellido
    FROM orders c
    LEFT JOIN operadores op ON c.id_operador = op.id
    WHERE c.orden_surtido = p_orden_surtido;
END
$$
DELIMITER ;

-- sp_buscar_series_existentes.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_buscar_series_existentes`$$
-- De una lista de series, devuelve las que ya están registradas (detección de duplicados).
CREATE PROCEDURE `sp_buscar_series_existentes`(IN p_series_json JSON)
BEGIN
    -- p_series_json: arreglo JSON de series, ej. '["ABC123","ABC124"]'
    SELECT r.series_code
    FROM registration r
    JOIN JSON_TABLE(p_series_json, '$[*]'
                    COLUMNS (serie VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci PATH '$')) AS lista
      ON r.series_code = lista.serie;
END
$$
DELIMITER ;

-- sp_calcular_puntaje.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_calcular_puntaje`$$
CREATE PROCEDURE `sp_calcular_puntaje`(
    IN p_id INT,
    IN p_alto VARCHAR(50),
    IN p_ancho VARCHAR(50),
    IN p_largo VARCHAR(50)
)
BEGIN
    DECLARE v_alto DECIMAL(10,2);
    DECLARE v_ancho DECIMAL(10,2);
    DECLARE v_largo DECIMAL(10,2);
    DECLARE v_volumen DECIMAL(15,2);
    DECLARE v_puntaje INT;

    -- default 1 si es NULL o 0
    SET v_alto = IFNULL(NULLIF(CAST(REGEXP_REPLACE(IFNULL(p_alto,''),'[^0-9.]','') AS DECIMAL(10,2)),0),1);
    SET v_ancho = IFNULL(NULLIF(CAST(REGEXP_REPLACE(IFNULL(p_ancho,''),'[^0-9.]','') AS DECIMAL(10,2)),0),1);
    SET v_largo = IFNULL(NULLIF(CAST(REGEXP_REPLACE(IFNULL(p_largo,''),'[^0-9.]','') AS DECIMAL(10,2)),0),1);

    SET v_volumen = v_alto * v_ancho * v_largo;

    IF v_volumen <= 10000 THEN
        SET v_puntaje = 1;
    ELSEIF v_volumen <= 80000 THEN
        SET v_puntaje = 2;
    ELSE
        SET v_puntaje = 3;
    END IF;

    INSERT INTO puntaje(id_product, puntaje_val)
    VALUES (p_id, v_puntaje)
    -- Corregimos el nombre de la columna en el UPDATE:
    ON DUPLICATE KEY UPDATE puntaje_val = v_puntaje; 
END
$$
DELIMITER ;

-- sp_cambiar_estado_a_validada.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_cambiar_estado_a_validada`$$
CREATE PROCEDURE `sp_cambiar_estado_a_validada`(
    IN p_id_pedido_caja INT
)
BEGIN
    UPDATE pedido_cajas_surtido 
    SET estado = 'VALIDADA' 
    WHERE id = p_id_pedido_caja;
END
$$
DELIMITER ;

-- sp_cambiar_status_pedido_pendiente.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_cambiar_status_pedido_pendiente`$$
CREATE PROCEDURE `sp_cambiar_status_pedido_pendiente`(
    IN p_order_id INT,
    IN p_operador_id INT,
    IN p_status_pos INT,
    IN p_motivo TEXT
)
BEGIN
    DECLARE v_status_actual ENUM(
        'Pendiente',
        'En curso',
        'Surtido',
        'Surtido parcial',
        'Enviado',
        'Entregado',
        'Cancelado'
    );

    -- 1️⃣ Obtener status actual
    SELECT status
    INTO v_status_actual
    FROM orders
    WHERE id = p_order_id
    FOR UPDATE;

    IF v_status_actual IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Pedido no existe';
    END IF;

    -- 2️⃣ Cambiar status usando TU SP
    CALL sp_modificar_status_pedido(p_order_id, p_status_pos);

    -- 3️⃣ Crear solicitud de autorización
    INSERT INTO solicitudes_autorizacion (
        order_id,
        operador_id,
        status_anterior,
        status_solicitado,
        motivo
    ) VALUES (
        p_order_id,
        p_operador_id,
        v_status_actual,
        p_status_pos,
        p_motivo
    );
END
$$
DELIMITER ;

-- sp_cambiar_status_registro.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_cambiar_status_registro`$$
CREATE PROCEDURE `sp_cambiar_status_registro`(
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
$$
DELIMITER ;

-- sp_cerrar_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_cerrar_caja`$$
CREATE PROCEDURE `sp_cerrar_caja`(
	IN p_id_pedido_caja INT,    
    IN p_id_catalogo_caja INT
)
BEGIN
    DECLARE v_id_master INT;
    DECLARE v_es_pallet BOOLEAN;

    -- 1. Identificar si lo que estamos cerrando es un Pallet o una Caja
    SELECT es_pallet, id_caja_master 
    INTO v_es_pallet, v_id_master 
    FROM pedido_cajas_surtido 
    WHERE id = p_id_pedido_caja;

    -- 2. Marcamos la unidad como CERRADA
    UPDATE pedido_cajas_surtido 
    SET estado = 'CERRADA', closed_at = NOW() 
    WHERE id = p_id_pedido_caja;

    -- 3. Lógica de actualización de plantillas y stock
    IF v_es_pallet THEN
        -- Si es PALLET:
        -- Solo descontamos stock del catálogo de pallets
        UPDATE catalogo_pallets 
        SET stock_disponible = stock_disponible - 1 
        WHERE id = p_id_catalogo_caja;
        
        -- Nota: No actualizamos master_boxes porque un pallet no es una "plantilla" de SKU
    ELSE
        -- Si es CAJA:
        -- Actualizamos la plantilla (master_boxes) para que el sistema "aprenda" 
        -- qué caja le queda mejor a estos productos en el futuro.
        IF p_id_catalogo_caja IS NOT NULL THEN
            UPDATE master_boxes 
            SET id_catalogo_caja = p_id_catalogo_caja 
            WHERE id = v_id_master;
            
            -- Descontamos stock del catálogo de cajas
            UPDATE catalogo_cajas 
            SET stock_disponible = stock_disponible - 1 
            WHERE id = p_id_catalogo_caja;
        END IF;
    END IF;
END
$$
DELIMITER ;

-- sp_cerrar_caja_surtido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_cerrar_caja_surtido`$$
-- Cierra una caja/pallet (genérico para los distintos flujos de cierre).
CREATE PROCEDURE `sp_cerrar_caja_surtido`(IN p_id INT, IN p_restar_esperado INT, IN p_registrar_cierre TINYINT)
BEGIN
    -- p_restar_esperado: piezas a descontar de total_esperado (0/NULL = no cambia)
    -- p_registrar_cierre: 1 = guardar la fecha de cierre (closed_at)
    UPDATE pedido_cajas_surtido
    SET estado = 'CERRADA',
        total_esperado = total_esperado - IFNULL(p_restar_esperado, 0),
        closed_at = IF(p_registrar_cierre = 1, NOW(), closed_at)
    WHERE id = p_id;
END
$$
DELIMITER ;

-- sp_cerrar_cajas_surtido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_cerrar_cajas_surtido`$$
CREATE PROCEDURE `sp_cerrar_cajas_surtido`(IN p_order_id INT)
BEGIN
    UPDATE pedido_cajas_surtido
    SET estado = 'CERRADA',
        closed_at = NOW()
    WHERE id_order = p_order_id
      AND estado = 'ABIERTA';
END
$$
DELIMITER ;

-- sp_comentarios_incidencia.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_comentarios_incidencia`$$
CREATE PROCEDURE `sp_comentarios_incidencia`(IN p_order_id INT)
BEGIN
	SELECT
    ci.order_id,
    ci.descripcion,
    ci.created_at,
    op.nombre AS operador_nombre
    from order_incidencias ci
	LEFT JOIN operadores op ON ci.id_operador = op.id
	WHERE ci.order_id = p_order_id
    ORDER BY ci.created_at DESC;
END
$$
DELIMITER ;

-- sp_comparar_pedido_auditoria.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_comparar_pedido_auditoria`$$
CREATE PROCEDURE `sp_comparar_pedido_auditoria`(IN p_id_auditoria INT)
BEGIN
    SELECT 
        ch.product_sku,
        ch.description,
        ch.amount_original AS cantidad_antes,
        IFNULL(c.amount, 0) AS cantidad_despues,
        (ch.amount_original - IFNULL(c.amount, 0)) AS diferencia
    FROM content_historico ch
    -- Usamos LEFT JOIN porque si el producto fue borrado por completo y su cantidad llegó a 0, 
    -- tu sistema actual lo elimina de la tabla 'content'. 
    -- El LEFT JOIN asegura que aún así podamos ver que antes existía.
    LEFT JOIN content c ON ch.id_order = c.id_order AND ch.product_sku = c.product_sku
    WHERE ch.id_auditoria = p_id_auditoria;
END
$$
DELIMITER ;

-- sp_contar_cajas_hijas_lista.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_contar_cajas_hijas_lista`$$
-- Conteo de cajas hijas para varios contenedores a la vez.
CREATE PROCEDURE `sp_contar_cajas_hijas_lista`(IN p_ids_json JSON)
BEGIN
    -- p_ids_json: arreglo JSON de ids de contenedores padre, ej. '[10, 11, 12]'
    SELECT pcs.parent_bulto_id, COUNT(*) AS total
    FROM pedido_cajas_surtido pcs
    JOIN JSON_TABLE(p_ids_json, '$[*]'
                    COLUMNS (id_padre INT PATH '$')) AS lista
      ON pcs.parent_bulto_id = lista.id_padre
    GROUP BY pcs.parent_bulto_id;
END
$$
DELIMITER ;

-- sp_contar_cajas_no_validadas.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_contar_cajas_no_validadas`$$
-- Cajas con producto que aún no pasan la validación de peso.
CREATE PROCEDURE `sp_contar_cajas_no_validadas`(IN p_order_id INT)
BEGIN
    SELECT COUNT(*) AS no_validadas
    FROM pedido_cajas_surtido pcs
    WHERE pcs.id_order = p_order_id
      AND pcs.estado <> 'VALIDADA'
      AND EXISTS (SELECT 1 FROM registration r WHERE r.id_pedido_caja = pcs.id);
END
$$
DELIMITER ;

-- sp_contar_cajas_por_orden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_contar_cajas_por_orden`$$
CREATE PROCEDURE `sp_contar_cajas_por_orden`(IN p_order_id INT)
BEGIN
    SELECT COUNT(*) as total FROM pedido_cajas_surtido WHERE id_order = p_order_id;
END
$$
DELIMITER ;

-- sp_contar_evidencias_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_contar_evidencias_pedido`$$
-- Cantidad de evidencias de un tipo para un pedido.
CREATE PROCEDURE `sp_contar_evidencias_pedido`(IN p_order_id INT, IN p_tipo VARCHAR(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT COUNT(*) AS total
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND tipo = p_tipo;
END
$$
DELIMITER ;

-- sp_contar_incidencias.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_contar_incidencias`$$
CREATE PROCEDURE `sp_contar_incidencias`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT COUNT(DISTINCT o.id) AS total
    FROM orders o
    INNER JOIN order_incidencias oi ON o.id = oi.order_id
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        );
END
$$
DELIMITER ;

-- sp_contar_incidencias_busqueda.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_contar_incidencias_busqueda`$$
CREATE PROCEDURE `sp_contar_incidencias_busqueda`(
    IN p_search_term VARCHAR(255),
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT COUNT(*) AS total FROM (
        SELECT o.id
        FROM orders o
        INNER JOIN order_incidencias oi ON o.id = oi.order_id
        WHERE 
            (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
        GROUP BY o.id, o.orden_surtido, o.cliente
        HAVING 
            o.orden_surtido LIKE p_search_term
            OR o.cliente LIKE p_search_term
            OR GROUP_CONCAT(DISTINCT oi.tipo SEPARATOR ', ') LIKE p_search_term
            OR GROUP_CONCAT(DISTINCT oi.area_responsable SEPARATOR ', ') LIKE p_search_term
    ) AS sub;
END
$$
DELIMITER ;

-- sp_contar_incidencias_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_contar_incidencias_pedido`$$
CREATE PROCEDURE `sp_contar_incidencias_pedido`(
    IN p_id_order INT
)
BEGIN
    SELECT COUNT(*) as total 
    FROM registration 
    WHERE order_id = p_id_order AND status = 'No surtido';
END
$$
DELIMITER ;

-- sp_contar_pedidos_sucursal.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_contar_pedidos_sucursal`$$
-- Total de pedidos visibles para una sucursal.
CREATE PROCEDURE `sp_contar_pedidos_sucursal`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT COUNT(id) AS total
    FROM orders
    WHERE (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(grupo_almacen, '')) <> 'ALMACENES MEXICO')
      );
END
$$
DELIMITER ;

-- sp_crear_master_box.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_crear_master_box`$$
CREATE PROCEDURE `sp_crear_master_box`(IN p_order_id INT, IN p_description TEXT)
BEGIN
    INSERT INTO master_boxes (id_order, description) VALUES (p_order_id, p_description);
    SELECT LAST_INSERT_ID() as last_id;
END
$$
DELIMITER ;

-- sp_crear_orden_cliente.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_crear_orden_cliente`$$
CREATE PROCEDURE `sp_crear_orden_cliente`(
    IN p_cliente VARCHAR(50),
    IN p_referencia VARCHAR(64),
    IN p_orden_surtido INT,
    IN p_warehouse INT,
    IN p_sku VARCHAR(32),
    IN p_cantidad INT
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_upc VARCHAR(13);
    DECLARE v_description TEXT;

    -- 1. Buscar o crear la orden
    SELECT id INTO v_order_id 
    FROM orders 
    WHERE orden_surtido = p_orden_surtido
    LIMIT 1;

    IF v_order_id IS NULL THEN
        INSERT INTO orders (
            cliente,
            referencia,
            orden_surtido,
            warehouse,
            status,
            tipo_origen,
            created_at
        )
        VALUES (
            p_cliente,
            p_referencia,
            p_orden_surtido,
            p_warehouse,
            'Pendiente',
            'cliente',  -- <-- Diferencia clave con ecommerce
            NOW()
        );

        SET v_order_id = LAST_INSERT_ID();
    END IF;

    -- 2. Obtener datos del catálogo de productos
    SELECT upc, name_product INTO v_upc, v_description 
    FROM products 
    WHERE sku = p_sku;

    -- 3. Insertar en la tabla content (una fila por cada unidad)
    WHILE p_cantidad > 0 DO
        INSERT INTO content (orden_surtido, id_order, product_sku, upc, description, amount)
        VALUES (p_orden_surtido, v_order_id, p_sku, v_upc, v_description, 1);
        SET p_cantidad = p_cantidad - 1;
    END WHILE;

END
$$
DELIMITER ;

-- sp_crear_orden_ecommerce.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_crear_orden_ecommerce`$$
CREATE PROCEDURE `sp_crear_orden_ecommerce`(
    IN p_cliente VARCHAR(50),
    IN p_referencia VARCHAR(64),
    IN p_orden_surtido INT,
    IN p_warehouse INT,
    IN p_sku VARCHAR(32),
    IN p_cantidad INT
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_upc VARCHAR(13);
    DECLARE v_description TEXT;

    -- Buscar o crear orden
    SELECT id INTO v_order_id 
    FROM orders 
    WHERE orden_surtido = p_orden_surtido
    LIMIT 1;

    IF v_order_id IS NULL THEN
        INSERT INTO orders (
            cliente,
            referencia,
            orden_surtido,
            warehouse,
            status,
            tipo_origen,
            created_at
        )
        VALUES (
            p_cliente,
            p_referencia,
            p_orden_surtido,
            p_warehouse,
            'Pendiente',
            'ecommerce',
            NOW()
        );

        SET v_order_id = LAST_INSERT_ID();
    END IF;


-- 2. Obtener datos del catálogo de productos para el contenido
    SELECT upc, name_product INTO v_upc, v_description 
    FROM products 
    WHERE sku = p_sku;

    -- 3. Insertar en la tabla content (una fila por cada unidad para tu sistema de trazabilidad)
    -- Usamos un bucle para que cada pieza tenga su propio ID único con amount = 1
    WHILE p_cantidad > 0 DO
        INSERT INTO content (orden_surtido, id_order, product_sku, upc, description, amount)
        VALUES (p_orden_surtido, v_order_id, p_sku, v_upc, v_description, 1);
        SET p_cantidad = p_cantidad - 1;
    END WHILE;

END
$$
DELIMITER ;

-- sp_ejecutar_reapertura.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_ejecutar_reapertura`$$
CREATE PROCEDURE `sp_ejecutar_reapertura`(
    IN p_order_id INT,
    IN p_id_pedido_caja INT,
    IN p_piezas_extra INT
)
BEGIN
    -- 1. Reabrimos la caja y le sumamos la capacidad extra solicitada
    -- (Es necesario sumar capacidad para que la pistola te deje meter más piezas)
    UPDATE pedido_cajas_surtido
    SET estado = 'ABIERTA',
        total_esperado = total_esperado + p_piezas_extra,
        closed_at = NULL
    WHERE id = p_id_pedido_caja;

    -- 2. Borramos el permiso para que se consuma y no lo vuelva a usar
    DELETE FROM autorizaciones_resurtido
    WHERE order_id = p_order_id AND tipo_permiso = 'reapertura_caja';
END
$$
DELIMITER ;

-- sp_eliminar_content.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_eliminar_content`$$
-- Elimina un renglón de contenido.
CREATE PROCEDURE `sp_eliminar_content`(IN p_content_id INT)
BEGIN
    DELETE FROM content
    WHERE id = p_content_id;
END
$$
DELIMITER ;

-- sp_eliminar_content_vacio.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_eliminar_content_vacio`$$
-- Limpia renglones de contenido que quedaron en cero.
CREATE PROCEDURE `sp_eliminar_content_vacio`(IN p_order_id INT)
BEGIN
    DELETE FROM content
    WHERE id_order = p_order_id
      AND amount <= 0;
END
$$
DELIMITER ;

-- sp_eliminar_envio_orden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_eliminar_envio_orden`$$
-- Quita la asignación de envío de una orden (para reasignarla).
CREATE PROCEDURE `sp_eliminar_envio_orden`(IN p_orden_surtido VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    DELETE FROM envios
    WHERE orden_surtido = p_orden_surtido;
END
$$
DELIMITER ;

-- sp_eliminar_evidencia.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_eliminar_evidencia`$$
-- Elimina una evidencia (opcionalmente solo si es del operador).
CREATE PROCEDURE `sp_eliminar_evidencia`(IN p_id INT, IN p_id_operador INT)
BEGIN
    -- p_id_operador: NULL para no restringir al dueño de la evidencia.
    DELETE FROM evidencias_pedido
    WHERE id = p_id
      AND (p_id_operador IS NULL OR id_operador = p_id_operador);
END
$$
DELIMITER ;

-- sp_eliminar_registros_por_order_id.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_eliminar_registros_por_order_id`$$
CREATE PROCEDURE `sp_eliminar_registros_por_order_id`(in p_order_id int)
BEGIN
delete  from registration
where order_id= p_order_id;
END
$$
DELIMITER ;

-- sp_eliminar_serie_escaneada.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_eliminar_serie_escaneada`$$
CREATE PROCEDURE `sp_eliminar_serie_escaneada`(
    IN p_series_code VARCHAR(100),
    IN p_order_id INT,
    IN p_restar_inventario INT
)
BEGIN
    DECLARE v_upc VARCHAR(20);

    -- 1. Si el usuario eligió la opción de restar inventario, hacemos la búsqueda y el descuento
    IF p_restar_inventario = 1 THEN
        SELECT upc INTO v_upc 
        FROM registration 
        WHERE series_code = p_series_code 
          AND order_id = p_order_id 
        LIMIT 1;

        IF v_upc IS NOT NULL THEN
            -- Agregamos LIMIT 1 para que solo reste de un registro y no de todos
            UPDATE content 
            SET Amount = Amount - 1 
            WHERE id_order = p_order_id 
              AND upc = v_upc 
              AND Amount > 0
            LIMIT 1;
        END IF;
    END IF;

    -- 2. Siempre eliminamos definitivamente el registro de la serie escaneada
    DELETE FROM registration 
    WHERE series_code = p_series_code 
      AND order_id = p_order_id;
end
$$
DELIMITER ;

-- sp_estado_reapertura_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_estado_reapertura_caja`$$
-- Banderas de reapertura de cajas: solicitud pendiente / permiso aprobado.
CREATE PROCEDURE `sp_estado_reapertura_caja`(IN p_order_id INT)
BEGIN
    SELECT
        EXISTS (SELECT 1 FROM solicitudes_autorizacion
                WHERE order_id = p_order_id
                  AND status_solicitado = 99
                  AND estado = 'Pendiente') AS solicitud_pendiente,
        EXISTS (SELECT 1 FROM autorizaciones_resurtido
                WHERE order_id = p_order_id
                  AND tipo_permiso = 'reapertura_caja'
                  AND autorizado = 'autorizado') AS reapertura_aprobada;
END
$$
DELIMITER ;

-- sp_evidencias_entrega_orden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_evidencias_entrega_orden`$$
-- Evidencias de entrega (excluye fotos de incidencia).
CREATE PROCEDURE `sp_evidencias_entrega_orden`(IN p_order_id INT)
BEGIN
    SELECT tipo, ruta_archivo, DATE_FORMAT(fecha, '%d/%m/%Y %h:%i %p') AS fecha
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND UPPER(tipo) NOT LIKE '%INCIDENCIA%'
    ORDER BY fecha DESC;
END
$$
DELIMITER ;

-- sp_faltantes_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_faltantes_pedido`$$
CREATE PROCEDURE `sp_faltantes_pedido`(
IN p_order_id INT
)
BEGIN
    SELECT 
        IFNULL(SUM(amount),0) -
        IFNULL(
            (SELECT COUNT(*) 
             FROM registration 
             WHERE order_id = p_order_id 
             AND status = 'Surtido'),
        0) AS faltantes
    FROM content
    WHERE id_order = p_order_id;
END
$$
DELIMITER ;

-- sp_finalizar_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_finalizar_pedido`$$
CREATE PROCEDURE `sp_finalizar_pedido`(IN p_id INT, IN p_operador_id INT)
BEGIN
	IF p_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = "Falta el ID del pedido";
    END IF;

    UPDATE orders 
    SET finished_at = CURRENT_TIMESTAMP, 
        `status` = "Surtido",
        id_operador = p_operador_id -- Necesitarías esta columna en tu tabla
    WHERE id = p_id;
END
# Se finaliza cambiando el estado del pedido por un "Entregado" por medio del ID del pedido
$$
DELIMITER ;

-- sp_finalizar_pedido_y_solicitud.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_finalizar_pedido_y_solicitud`$$
CREATE PROCEDURE `sp_finalizar_pedido_y_solicitud`(
    IN p_order_id INT,
    IN p_operador_id INT,
    IN p_motivo TEXT
)
BEGIN
    DECLARE v_status_actual VARCHAR(50);
    DECLARE v_status_solicitado INT;

    -- Manejar valor por defecto del motivo
    IF p_motivo IS NULL OR p_motivo = '' THEN
        SET p_motivo = 'Para surtir';
    END IF;

    -- Status solicitado como entero (Surtido = 2, ajustar según tu lógica)
    SET v_status_solicitado = 2;

    -- Obtener status actual
    SELECT status
    INTO v_status_actual
    FROM orders
    WHERE id = p_order_id
    FOR UPDATE;

    IF v_status_actual IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pedido no existe';
    END IF;

    -- Cambiar status del pedido
    CALL sp_finalizar_pedido(p_order_id, p_operador_id);

    -- Crear solicitud de autorización
    INSERT INTO solicitudes_autorizacion (
        order_id,
        operador_id,
        status_anterior,
        status_solicitado,
        motivo
    ) VALUES (
        p_order_id,
        p_operador_id,
        v_status_actual,
        v_status_solicitado,
        p_motivo
    );
END
$$
DELIMITER ;

-- sp_fue_surtido_parcial.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_fue_surtido_parcial`$$
CREATE PROCEDURE `sp_fue_surtido_parcial`(
    IN p_order_id INT
)
BEGIN
    IF EXISTS (
        SELECT 1 
        FROM order_incidencias 
        WHERE order_id = p_order_id 
        AND tipo <> 'Cancelacion Cliente'
        LIMIT 1
    )
    OR EXISTS (
        SELECT 1 
        FROM product_incidencias 
        WHERE order_id = p_order_id 
        AND tipo <> 'Cancelacion Cliente'
        LIMIT 1
    ) THEN
        SELECT 1 AS resultado;
    ELSE
        SELECT 0 AS resultado;
    END IF;
END
$$
DELIMITER ;

-- sp_gestionar_cajas_surtido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_gestionar_cajas_surtido`$$
CREATE PROCEDURE `sp_gestionar_cajas_surtido`(IN p_order_id INT)
BEGIN
    DECLARE v_faltantes INT DEFAULT 0;
    DECLARE v_total_planeado INT DEFAULT 0;
    DECLARE v_total_escaneado INT DEFAULT 0;
    DECLARE v_lock_name VARCHAR(100);
    DECLARE v_obtuvo_lock INT DEFAULT 0;

    SET v_lock_name = CONCAT('gestion_cajas_order_', p_order_id);

    --  Serializa: solo UNA ejecución de este SP a la vez por orden.
    -- Si otro operador ya está limpiando esta misma orden, espera hasta 5s;
    -- si no logra el lock, sale sin hacer nada (mejor no limpiar, que limpiar mal).
    SELECT GET_LOCK(v_lock_name, 5) INTO v_obtuvo_lock;

    IF v_obtuvo_lock = 1 THEN

        -- 1. Calcular el progreso exacto del pedido
        SELECT IFNULL(SUM(amount), 0) INTO v_total_planeado
        FROM content
        WHERE id_order = p_order_id;

        SELECT COUNT(id) INTO v_total_escaneado
        FROM registration
        WHERE order_id = p_order_id AND status = 'Surtido';

        SET v_faltantes = v_total_planeado - v_total_escaneado;

        -- 2. LIMPIEZA DE RUTINA (Para el flujo normal)
        --  Grace period: nunca toca bultos creados en los últimos 5 segundos,
        -- para no pisar una caja que apenas se está vinculando a su contenido.
        DELETE FROM pedido_cajas_surtido
        WHERE id_order = p_order_id
          AND estado = 'ABIERTA'
          AND created_at < (NOW() - INTERVAL 5 SECOND)
          AND id NOT IN (
              SELECT DISTINCT id_pedido_caja 
              FROM content 
              WHERE id_order = p_order_id AND id_pedido_caja IS NOT NULL
          )
          AND id NOT IN (
              SELECT parent_bulto_id FROM (
                  SELECT DISTINCT parent_bulto_id 
                  FROM pedido_cajas_surtido 
                  WHERE id_order = p_order_id AND parent_bulto_id IS NOT NULL
              ) AS temp1
          );

        -- 3. ACCIONES EXCLUSIVAS AL LLEGAR AL 100% DEL PEDIDO
        IF v_faltantes <= 0 THEN
            
            -- A. ELIMINACIÓN DE CAJAS FANTASMAS (mismo grace period)
            DELETE FROM pedido_cajas_surtido
            WHERE id_order = p_order_id
              AND estado = 'ABIERTA'
              AND created_at < (NOW() - INTERVAL 5 SECOND)
              AND id NOT IN (
                  SELECT DISTINCT id_pedido_caja 
                  FROM registration 
                  WHERE order_id = p_order_id AND id_pedido_caja IS NOT NULL
              )
              AND id NOT IN (
                  SELECT parent_bulto_id FROM (
                      SELECT DISTINCT parent_bulto_id 
                      FROM pedido_cajas_surtido 
                      WHERE id_order = p_order_id AND parent_bulto_id IS NOT NULL
                  ) AS temp2
              );

            -- B. CIERRE FINAL DE UNIDADES VÁLIDAS
            UPDATE pedido_cajas_surtido
            SET estado = 'CERRADA',
                closed_at = NOW()
            WHERE id_order = p_order_id
              AND estado = 'ABIERTA';
              
        END IF;

        -- Libera el lock siempre, incluso si algo falla arriba
        DO RELEASE_LOCK(v_lock_name);

    END IF;
    -- Si no obtuvo el lock (otro proceso lo tiene), simplemente no hace nada esta vez.
    -- La próxima llamada (del siguiente escaneo) lo volverá a intentar.
END
$$
DELIMITER ;

-- sp_guardar_incidencia_envio.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_guardar_incidencia_envio`$$
-- Crea o actualiza la incidencia de envío de una orden.
CREATE PROCEDURE `sp_guardar_incidencia_envio`(IN p_order_id INT, IN p_descripcion TEXT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    -- Una incidencia por orden: si ya existe, se reemplaza la descripción.
    INSERT INTO envios_incidencias (order_id, descripcion)
    VALUES (p_order_id, p_descripcion)
    ON DUPLICATE KEY UPDATE descripcion = p_descripcion;
END
$$
DELIMITER ;

-- sp_guardar_refresh_token.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_guardar_refresh_token`$$
CREATE PROCEDURE `sp_guardar_refresh_token`(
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
$$
DELIMITER ;

-- sp_identificar_proveedor_guia.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_identificar_proveedor_guia`$$
-- Paquetería y orden asociadas a una guía u orden de surtido.
CREATE PROCEDURE `sp_identificar_proveedor_guia`(IN p_termino VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT e.paqueteria, e.orden_surtido
    FROM envios e
    LEFT JOIN envios_guias g ON g.orden_surtido = e.orden_surtido
    WHERE g.guia = p_termino COLLATE utf8mb4_general_ci
       OR e.orden_surtido = p_termino
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_incidencias_envio_orden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_incidencias_envio_orden`$$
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
$$
DELIMITER ;

-- sp_incidencias_por_orden_surtido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_incidencias_por_orden_surtido`$$
CREATE PROCEDURE `sp_incidencias_por_orden_surtido`(IN p_orden_surtido INT)
BEGIN
    SELECT 
        oi.id AS incidencia_id,
        oi.tipo,
        oi.descripcion,
        oi.area_responsable,
        oi.created_at AS fecha_incidencia,
        oi.id_operador,
        CONCAT(op.nombre, ' ', op.apellido) AS operador_nombre_completo,

        o.id AS order_id,
        o.cliente,
        o.referencia,
        o.orden_surtido,
        o.warehouse,
        o.grupo_almacen,
        o.direccion_envio,
        o.status,
        o.fecha_pedido

    FROM order_incidencias oi
    INNER JOIN orders o 
        ON oi.order_id = o.id
    LEFT JOIN operadores op
        ON oi.id_operador = op.id

    WHERE o.orden_surtido = p_orden_surtido

    ORDER BY oi.created_at DESC;

END
$$
DELIMITER ;

-- sp_info_caja_actual.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_info_caja_actual`$$
CREATE PROCEDURE `sp_info_caja_actual`(IN p_id_pedido_caja INT)
BEGIN
    SELECT 
        pcs.total_esperado AS total_esperado, 
        pcs.es_pallet,
        pcs.modo_libre, 
        pcs.parent_bulto_id AS id_caja_padre,
        pcs.id_caja_master,  -- CORRECCIÓN: ¡Aquí está la columna que le faltaba a Python!
        (SELECT COUNT(*) FROM registration WHERE id_pedido_caja = p_id_pedido_caja) AS escaneados
    FROM pedido_cajas_surtido pcs
    WHERE pcs.id = p_id_pedido_caja;
END
$$
DELIMITER ;

-- sp_info_ultimo_bulto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_info_ultimo_bulto`$$
CREATE PROCEDURE `sp_info_ultimo_bulto`(IN p_order_id INT
)
BEGIN
    SELECT numero_caja, id_caja_master, orden_surtido
    FROM pedido_cajas_surtido
    WHERE id_order = p_order_id
    ORDER BY numero_caja DESC
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_insert_comentario.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_insert_comentario`$$
CREATE PROCEDURE `sp_insert_comentario`(
in p_order_id int,
in p_id_admin int,
in p_id_operador int,
in p_contenido text
)
BEGIN
	insert into comentarios ( order_id,  contenido , id_admin, id_operador)
    values (p_order_id, p_contenido ,p_id_admin, p_id_operador);
END
$$
DELIMITER ;

-- sp_insertar_bulto_surtido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_insertar_bulto_surtido`$$
CREATE PROCEDURE `sp_insertar_bulto_surtido`(
	IN p_order_id INT, 
    IN p_orden_surtido INT, 
    IN p_id_caja_master INT, 
    IN p_id_catalogo_caja INT, 
    IN p_numero_caja INT, 
    IN p_total_esperado INT, 
    IN p_peso_esperado FLOAT,
    IN p_es_pallet TINYINT(1),
    IN p_modo_libre TINYINT(1),
    IN p_parent_bulto_id INT  -- NUEVO: Ahora sí va a saber quién es su padre
)
BEGIN
    INSERT INTO pedido_cajas_surtido 
    (id_order, orden_surtido, id_caja_master, id_catalogo_caja, numero_caja, total_esperado, peso_esperado, estado, es_pallet, modo_libre, parent_bulto_id)
    VALUES (p_order_id, p_orden_surtido, p_id_caja_master, p_id_catalogo_caja, p_numero_caja, p_total_esperado, p_peso_esperado, 'ABIERTA', p_es_pallet, p_modo_libre, p_parent_bulto_id);
    
    SELECT LAST_INSERT_ID() AS id_bulto;
END
$$
DELIMITER ;

-- sp_insertar_content_bulto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_insertar_content_bulto`$$
CREATE PROCEDURE `sp_insertar_content_bulto`(   
	IN p_orden_surtido VARCHAR(50),
    IN p_master_id INT,
    IN p_order_id INT,
    IN p_sku VARCHAR(50),
    IN p_upc VARCHAR(50),
    IN p_descripcion VARCHAR(255),
    IN p_cantidad INT,
    IN p_bulto_id INT)
BEGIN
    INSERT INTO content
        (orden_surtido, id_caja_master, id_order, product_sku, upc, description, amount, id_pedido_caja)
    VALUES
        (p_orden_surtido, p_master_id, p_order_id, p_sku, p_upc, p_descripcion, p_cantidad, p_bulto_id);
END
$$
DELIMITER ;

-- sp_insertar_evidencia.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_insertar_evidencia`$$
CREATE PROCEDURE `sp_insertar_evidencia`(
    IN p_order_id INT,
    IN p_ruta_archivo VARCHAR(255),
    IN p_tipo VARCHAR(20),
    IN p_id_operador INT -- Nuevo parámetro
)
BEGIN
    INSERT INTO evidencias_pedido (order_id, ruta_archivo, tipo, id_operador)
    VALUES (p_order_id, p_ruta_archivo, p_tipo, p_id_operador);
END
$$
DELIMITER ;

-- sp_insertar_incidencia.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_insertar_incidencia`$$
CREATE PROCEDURE `sp_insertar_incidencia`(
    IN p_order_id INT,
    IN p_tipo VARCHAR(50),
    IN p_id_operador INT,
    IN p_area VARCHAR(50), -- NUEVO PARÁMETRO
    IN p_descripcion TEXT
)
BEGIN
    INSERT INTO order_incidencias (order_id, tipo, id_operador, area_responsable, descripcion)
    VALUES (p_order_id, p_tipo, p_id_operador, p_area, p_descripcion);
END
$$
DELIMITER ;

-- sp_insertar_incidencia_producto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_insertar_incidencia_producto`$$
CREATE PROCEDURE `sp_insertar_incidencia_producto`(
    IN p_series_code VARCHAR(13),
    IN p_order_id INT,
    IN p_orden_surtido INT,
    IN p_sku VARCHAR(32),
    IN p_tipo VARCHAR(50),
    IN p_descripcion TEXT
)
BEGIN
    INSERT INTO product_incidencias (
        series_code,
        order_id,
        orden_surtido,
        sku,
        tipo,
        descripcion
    )
    VALUES (
        p_series_code,
        p_order_id,
        p_orden_surtido,
        p_sku,
        p_tipo,
        p_descripcion
    );
END
$$
DELIMITER ;

-- sp_insertar_nuevo_producto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_insertar_nuevo_producto`$$
CREATE PROCEDURE `sp_insertar_nuevo_producto`(in p_upc varchar(13), p_name_product text, p_sku varchar(32),  p_medida_alto_producto varchar(7), 
p_medida_ancho_producto varchar(7), p_medida_largo_producto varchar(7), p_peso_producto float)
BEGIN
	if (p_upc and p_name_product and  p_sku and p_medida_alto_producto and p_medida_ancho_producto
    and p_medida_largo_producto and p_peso_producto is null) then
		signal sqlstate '45000' set message_text = 
        "Se requieren todos los campos para agregar un nuevo producto a la base de datos";
	end if;
    
  if exists (select sku from products where sku = p_sku) then
    signal sqlstate '45000' set message_text = "El SKU ingresado ya existe";
  else 
    insert into products (upc, name_product, sku, medida_alto_producto ,medida_ancho_producto, medida_largo_producto, peso_producto) values (p_upc, p_name_product, p_sku, p_medida_alto_producto, p_medida_ancho_producto,p_medida_largo_producto,p_peso_producto);
  end if;
END

# Se agrega un nuevo producto a la tabla de products ingresando los datos completos del producto
# UPC, nombre del producto, SKU, medidas (alto, ancho, largo) y peso del producto
$$
DELIMITER ;

-- sp_limpiar_asignacion.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_limpiar_asignacion`$$
CREATE PROCEDURE `sp_limpiar_asignacion`(
    IN p_orden_surtido INT
)
BEGIN
    -- 1. Borramos cualquier registro previo de envíos para esta orden
    DELETE FROM envios 
    WHERE orden_surtido = p_orden_surtido;
    
    -- 2. Por seguridad, regresamos el estatus a 'Surtido'
    -- Así, si la transacción falla a la mitad, la orden no se queda
    -- falsamente marcada como 'Enviado' sin tener un camión asignado.
    UPDATE orders 
    SET status = 'Surtido' 
    WHERE orden_surtido = p_orden_surtido 
      AND status = 'Enviado';
END
$$
DELIMITER ;

-- sp_listar_cajas_cerradas_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_cajas_cerradas_pedido`$$
-- Cajas cerradas/validadas de un pedido con piezas reales.
CREATE PROCEDURE `sp_listar_cajas_cerradas_pedido`(IN p_order_id INT)
BEGIN
    SELECT pcs.id,
           pcs.numero_caja,
           pcs.es_pallet,
           (SELECT COUNT(*) FROM registration r
             WHERE r.id_pedido_caja = pcs.id AND r.status = 'Surtido') AS cantidad_actual
    FROM pedido_cajas_surtido pcs
    WHERE pcs.id_order = p_order_id
      AND pcs.estado IN ('CERRADA', 'VALIDADA');
END
$$
DELIMITER ;

-- sp_listar_cajas_hijas.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_cajas_hijas`$$
-- Cajas hijas de un pallet/contenedor.
CREATE PROCEDURE `sp_listar_cajas_hijas`(IN p_parent_id INT)
BEGIN
    SELECT id, numero_caja
    FROM pedido_cajas_surtido
    WHERE parent_bulto_id = p_parent_id
    ORDER BY numero_caja;
END
$$
DELIMITER ;

-- sp_listar_comentarios.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_comentarios`$$
CREATE PROCEDURE `sp_listar_comentarios`(IN p_order_id INT)
BEGIN
    SELECT 
        c.id,
        c.order_id,
        c.contenido,
        a.nombre AS admin_nombre,
        op.nombre AS operador_nombre,
        c.fecha
    FROM comentarios c
    LEFT JOIN administradores a ON c.id_admin = a.id
    LEFT JOIN operadores op ON c.id_operador = op.id
    WHERE c.order_id = p_order_id
    ORDER BY c.fecha DESC;
END
$$
DELIMITER ;

-- sp_listar_content_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_content_pedido`$$
-- Renglones de contenido (SKU, cantidad) de un pedido.
CREATE PROCEDURE `sp_listar_content_pedido`(IN p_order_id INT)
BEGIN
    SELECT product_sku, amount
    FROM content
    WHERE id_order = p_order_id;
END
$$
DELIMITER ;

-- sp_listar_credenciales_admin.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_credenciales_admin`$$
-- Credenciales de administradores (solo para la migración a hash).
CREATE PROCEDURE `sp_listar_credenciales_admin`()
BEGIN
    SELECT id, contrasena
    FROM administradores;
END
$$
DELIMITER ;

-- sp_listar_credenciales_operador.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_credenciales_operador`$$
-- Credenciales de operadores (solo para la migración a hash).
CREATE PROCEDURE `sp_listar_credenciales_operador`()
BEGIN
    SELECT id, contrasena
    FROM operadores;
END
$$
DELIMITER ;

-- sp_listar_entregas_sucursal.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_entregas_sucursal`$$
-- Pedidos entregados visibles para una sucursal.
CREATE PROCEDURE `sp_listar_entregas_sucursal`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT id, orden_surtido, cliente, recibido_por, status, created_at
    FROM orders
    WHERE status = 'Entregado'
      AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
         OR (UPPER(TRIM(p_sucursal)) = 'CDMX'
             AND UPPER(IFNULL(grupo_almacen, '')) = 'ALMACENES MEXICO')
         OR (UPPER(TRIM(p_sucursal)) NOT IN ('TODAS', 'CDMX')
             AND UPPER(IFNULL(grupo_almacen, '')) <> 'ALMACENES MEXICO')
      )
    ORDER BY id DESC;
END
$$
DELIMITER ;

-- sp_listar_evidencias_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_evidencias_pedido`$$
-- Evidencias de un pedido con filtros opcionales. Genérico.
CREATE PROCEDURE `sp_listar_evidencias_pedido`(IN p_order_id INT, IN p_tipos VARCHAR(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_id_operador INT)
BEGIN
    -- p_tipos: lista separada por comas (ej. 'ANTES_PESO,DESPUES_PESO') o NULL para todas.
    -- p_id_operador: NULL para no filtrar por operador.
    SELECT id, order_id, ruta_archivo, tipo, fecha, id_operador
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND (p_tipos IS NULL OR p_tipos = '' OR FIND_IN_SET(UPPER(tipo), UPPER(p_tipos)) > 0)
      AND (p_id_operador IS NULL OR id_operador = p_id_operador)
    ORDER BY id ASC;
END
$$
DELIMITER ;

-- sp_listar_guias_orden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_guias_orden`$$
-- Guías de paquetería de una orden.
CREATE PROCEDURE `sp_listar_guias_orden`(IN p_orden_surtido INT)
BEGIN
    SELECT guia
    FROM envios_guias
    WHERE orden_surtido = p_orden_surtido
    ORDER BY id;
END
$$
DELIMITER ;

-- sp_listar_nombres_operadores.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_nombres_operadores`$$
-- Nombres de todos los operadores (lista de auditores).
CREATE PROCEDURE `sp_listar_nombres_operadores`()
BEGIN
    SELECT nombre, apellido
    FROM operadores;
END
$$
DELIMITER ;

-- sp_listar_operadores_sucursal.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_operadores_sucursal`$$
-- Operadores (no choferes) visibles para una sucursal.
CREATE PROCEDURE `sp_listar_operadores_sucursal`(IN p_sucursal VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT id, nombre, apellido
    FROM operadores
    WHERE tipo_empleado <> 'Chofer'
      AND (UPPER(TRIM(p_sucursal)) = 'TODAS'
           OR UPPER(TRIM(IFNULL(sucursal, 'Guadalajara'))) = UPPER(TRIM(p_sucursal)))
    ORDER BY nombre ASC;
END
$$
DELIMITER ;

-- sp_listar_series_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_series_pedido`$$
-- Series escaneadas de un pedido.
CREATE PROCEDURE `sp_listar_series_pedido`(IN p_order_id INT)
BEGIN
    SELECT upc, series_code, status
    FROM registration
    WHERE order_id = p_order_id
    ORDER BY series_code;
END
$$
DELIMITER ;

-- sp_listar_solicitudes_pendientes.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_listar_solicitudes_pendientes`$$
CREATE PROCEDURE `sp_listar_solicitudes_pendientes`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        sa.id AS solicitud_id,
        sa.order_id,
        sa.status_solicitado,
        sa.estado,
        sa.motivo,
        sa.autorizado_por,
        sa.fecha_creacion,
        sa.fecha_autorizacion,
        o.status AS status_actual
    FROM solicitudes_autorizacion sa
    INNER JOIN orders o ON o.id = sa.order_id
    WHERE (
           sa.estado = 'Pendiente' 
           OR (sa.estado IN ('Aprobado', 'Rechazado') AND sa.fecha_autorizacion >= DATE_SUB(NOW(), INTERVAL 1 WEEK))
        )
        AND (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    ORDER BY sa.fecha_creacion DESC;
END
$$
DELIMITER ;

-- sp_llamar_registros_pdf.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_llamar_registros_pdf`$$
CREATE PROCEDURE `sp_llamar_registros_pdf`(IN p_order_id INT)
BEGIN
    IF p_order_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = "Se requiere un ID"; END IF;

    SELECT
        pcs.id_caja_master AS caja_id,        
        
        -- Contador separado para el reporte
        (SELECT COUNT(*) FROM pedido_cajas_surtido p2 
         WHERE p2.id_order = pcs.id_order 
           AND p2.es_pallet = pcs.es_pallet 
           AND p2.id <= pcs.id) AS numero_caja,       
           
        p.sku AS sku,                 
        p.name_product AS descripcion,       
        r.upc AS upc,                         
        COUNT(r.id) AS piezas               
    FROM pedido_cajas_surtido pcs
    INNER JOIN registration r ON r.id_pedido_caja = pcs.id
    INNER JOIN products p ON r.upc = p.upc
    WHERE pcs.id_order = p_order_id 
      AND r.status = 'Surtido'
      
    -- CORRECCIÓN: Agregamos pcs.id, pcs.id_order y pcs.es_pallet al GROUP BY
    -- para cumplir con las reglas estrictas de MySQL.
    GROUP BY 
        pcs.id, 
        pcs.id_caja_master, 
        pcs.id_order, 
        pcs.es_pallet, 
        p.sku, 
        p.name_product, 
        r.upc
        
    ORDER BY pcs.id_caja_master ASC, pcs.id ASC, p.sku ASC;
END
$$
DELIMITER ;

-- sp_llamar_registros_pdf_caja_individual.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_llamar_registros_pdf_caja_individual`$$
CREATE PROCEDURE `sp_llamar_registros_pdf_caja_individual`(IN p_id_pedido_caja INT)
BEGIN
    SELECT p.sku AS sku, p.name_product AS descripcion, r.upc AS upc, COUNT(r.id) AS piezas
    FROM registration r
    INNER JOIN products p ON r.upc = p.upc
    WHERE r.id_pedido_caja = p_id_pedido_caja AND r.status = 'Surtido'
    GROUP BY p.sku, p.name_product, r.upc
        
    UNION ALL
    
    SELECT 
        -- Contador separado para el PDF interior
        CONCAT('CAJA-', 
            (SELECT COUNT(*) FROM pedido_cajas_surtido p2 
             WHERE p2.id_order = pcs.id_order 
               AND p2.es_pallet = pcs.es_pallet 
               AND p2.id <= pcs.id)
        ) AS sku,
        CONCAT('Sub-Caja Interna (Contiene ', pcs.total_esperado, ' piezas)') AS descripcion,
        'N/A' AS upc, 1 AS piezas
    FROM pedido_cajas_surtido pcs
    WHERE pcs.parent_bulto_id = p_id_pedido_caja AND pcs.estado = 'CERRADA'
    ORDER BY sku;
END
$$
DELIMITER ;

-- sp_marcar_orden_entregada.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_marcar_orden_entregada`$$
-- Marca una orden como entregada con la fecha de la paquetería.
CREATE PROCEDURE `sp_marcar_orden_entregada`(IN p_orden_surtido VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_fecha_entrega VARCHAR(40) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    -- p_fecha_entrega: fecha reportada por la paquetería (NULL = ahora)
    UPDATE orders
    SET status = 'Entregado',
        fecha_entrega = COALESCE(p_fecha_entrega, CURRENT_TIMESTAMP)
    WHERE orden_surtido = p_orden_surtido
      AND status <> 'Entregado';
END
$$
DELIMITER ;

-- sp_marcar_pedido_auditado.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_marcar_pedido_auditado`$$
-- Marca un pedido como auditado.
CREATE PROCEDURE `sp_marcar_pedido_auditado`(IN p_order_id INT, IN p_auditor VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE orders
    SET auditado = 1,
        auditor_nombre = p_auditor
    WHERE id = p_order_id;
END
$$
DELIMITER ;

-- sp_modificar_status_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_modificar_status_pedido`$$
CREATE PROCEDURE `sp_modificar_status_pedido`(
    IN p_id INT,
    IN p_status_pos INT
)
BEGIN
    DECLARE v_status ENUM(
        'Pendiente',
        'En curso',
        'Surtido',
        'Surtido parcial',
        'Enviado',
        'Entregado',
        'Cancelado'
    );

    IF p_status_pos IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Se requiere el status';
    END IF;

    CASE p_status_pos
        WHEN 1 THEN SET v_status = 'Pendiente';
        WHEN 2 THEN SET v_status = 'En curso';
        WHEN 3 THEN SET v_status = 'Surtido';
        WHEN 4 THEN SET v_status = 'Surtido parcial';
        WHEN 5 THEN SET v_status = 'Enviado';
        WHEN 6 THEN SET v_status = 'Entregado';
        WHEN 7 THEN SET v_status = 'Cancelado';
        ELSE
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Status no válido';
    END CASE;

    UPDATE orders
    SET status = v_status
    WHERE id = p_id;

    SELECT CONCAT('El pedido fue actualizado a: ', v_status) AS mensaje;
END


# Se modifica el estatus de un pedido a traves de su id
$$
DELIMITER ;

-- sp_mostrar_contenido_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_mostrar_contenido_pedido`$$
CREATE PROCEDURE `sp_mostrar_contenido_pedido`(in p_orden_surtido int)
BEGIN
	if p_orden_surtido is null then
		signal sqlstate '45000' set message_text = 
        "Se requieren todos los campos para agregar un nuevo producto a la base de datos";
	end if;

	if exists (select orden_surtido from content where orden_surtido = p_orden_surtido) then	
        select id_caja_master, id_pedido_caja, product_sku, `description`, amount from content
        where orden_surtido = p_orden_surtido
        ORDER BY CAST(id_pedido_caja AS UNSIGNED) ASC;
	else 
		SIGNAL SQLSTATE '45000' set MESSAGE_TEXT	= "Pedido no encontrado con la orden de surtido proporcionado";
	end if;
END
$$
DELIMITER ;

-- sp_mover_serie_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_mover_serie_caja`$$
-- Mueve una serie de una caja a otra y ajusta el contenido de ambas.
CREATE PROCEDURE `sp_mover_serie_caja`(IN p_order_id INT, IN p_series_code VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_upc VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_caja_origen INT, IN p_caja_destino INT)
BEGIN
    DECLARE v_content_destino INT;

    -- 1. La serie cambia de caja
    UPDATE registration
    SET id_pedido_caja = p_caja_destino
    WHERE series_code = p_series_code
      AND order_id = p_order_id;

    -- 2. Una pieza menos en la caja origen
    UPDATE content
    SET amount = amount - 1
    WHERE id_pedido_caja = p_caja_origen
      AND upc = p_upc
    LIMIT 1;

    -- 3. Una pieza más en la caja destino (si no tenía ese producto, se clona el renglón)
    SET v_content_destino = (SELECT id FROM content
                             WHERE id_pedido_caja = p_caja_destino AND upc = p_upc
                             LIMIT 1);

    IF v_content_destino IS NOT NULL THEN
        UPDATE content
        SET amount = amount + 1
        WHERE id = v_content_destino;
    ELSE
        INSERT INTO content (orden_surtido, id_order, product_sku, upc, description,
                             amount, id_pedido_caja, id_caja_master)
        SELECT orden_surtido, p_order_id, product_sku, upc, description,
               1, p_caja_destino, id_caja_master
        FROM content
        WHERE id_pedido_caja = p_caja_origen
          AND upc = p_upc
        LIMIT 1;
    END IF;
END
$$
DELIMITER ;

-- sp_obtener_admin_login.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_admin_login`$$
-- Administrador activo por correo (incluye el hash para verificarlo en la app).
CREATE PROCEDURE `sp_obtener_admin_login`(IN p_correo VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT *
    FROM administradores
    WHERE correo = p_correo
      AND activo = 1
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_admin_mapear_id.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_admin_mapear_id`$$
CREATE PROCEDURE `sp_obtener_admin_mapear_id`()
BEGIN
	SELECT id, nombre, apellido FROM administradores;
END
$$
DELIMITER ;

-- sp_obtener_admin_por_id.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_admin_por_id`$$
CREATE PROCEDURE `sp_obtener_admin_por_id`(IN p_id INT)
BEGIN
    SELECT id, nombre, apellido, correo ,rol
    FROM administradores
    WHERE id = p_id;
END
$$
DELIMITER ;

-- sp_obtener_caja_detalle_completo.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_caja_detalle_completo`$$
CREATE PROCEDURE `sp_obtener_caja_detalle_completo`(
    IN p_id_pedido_caja INT
)
BEGIN
    SELECT 
        pcs.*, 
        -- Si id_catalogo_caja está en cajas, trae ese nombre; si no, el del pallet
        COALESCE(cc.nombre_caja, cp.nombre_pallet) AS nombre_caja,
        COALESCE(cc.alto, cp.alto_maximo) AS alto,
        COALESCE(cc.ancho, cp.ancho) AS ancho,
        COALESCE(cc.largo, cp.largo) AS largo,
        COALESCE(cc.peso_vacia, cp.peso_vacio) AS peso_vacia,
        'MIXTO' AS sku_referencia 
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_catalogo_caja = cc.id AND pcs.es_pallet = 0
    LEFT JOIN catalogo_pallets cp ON pcs.id_catalogo_caja = cp.id AND pcs.es_pallet = 1
    WHERE pcs.id = p_id_pedido_caja;
END
$$
DELIMITER ;

-- sp_obtener_caja_para_pesaje.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_caja_para_pesaje`$$
CREATE PROCEDURE `sp_obtener_caja_para_pesaje`(
	IN p_id_order INT
)
BEGIN
    -- 1. Intentamos buscar cajas que SI TENGAN productos (registrations)
    -- y que estén en estado ABIERTA o CERRADA.
    SELECT pcs.*, cc.largo, cc.ancho, cc.alto 
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_caja_master = cc.id
    WHERE pcs.id_order = p_id_order 
      AND pcs.estado IN ('CERRADA', 'ABIERTA')
      -- Condición clave: Solo cajas que tengan al menos 1 producto registrado
      AND EXISTS (SELECT 1 FROM registration WHERE id_pedido_caja = pcs.id)
    ORDER BY FIELD(pcs.estado, 'CERRADA', 'ABIERTA'), pcs.numero_caja ASC 
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_caja_surtido_por_id.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_caja_surtido_por_id`$$
-- Datos básicos de una caja/pallet.
CREATE PROCEDURE `sp_obtener_caja_surtido_por_id`(IN p_id INT)
BEGIN
    SELECT id, id_order, numero_caja, es_pallet, estado, parent_bulto_id
    FROM pedido_cajas_surtido
    WHERE id = p_id;
END
$$
DELIMITER ;

-- sp_obtener_cajas_pendientes.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_cajas_pendientes`$$
CREATE PROCEDURE `sp_obtener_cajas_pendientes`(
    IN p_id_order INT
)
BEGIN
    SELECT COUNT(*) as pendientes 
    FROM pedido_cajas_surtido 
    WHERE id_order = p_id_order 
		AND estado IN ('ABIERTA', 'PENDIENTE')
        AND total_esperado > 0;
END
$$
DELIMITER ;

-- sp_obtener_cajas_por_order.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_cajas_por_order`$$
CREATE PROCEDURE `sp_obtener_cajas_por_order`(IN p_order_id INT)
BEGIN
    SELECT 
        pcs.id,
        o.orden_surtido, 
        o.cliente,
        o.direccion_envio,
        pcs.numero_caja,
        pcs.es_pallet,
        CONCAT(IFNULL(op.nombre, 'Operador'), ' ', IFNULL(op.apellido, '')) AS nombre_operador,
        IFNULL(pcs.closed_at, CURRENT_TIMESTAMP) AS closed_at
    FROM pedido_cajas_surtido pcs
    JOIN orders o ON pcs.id_order = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    WHERE pcs.id_order = p_order_id
    ORDER BY pcs.numero_caja ASC;
END
$$
DELIMITER ;

-- sp_obtener_catalogo_cajas_volumen.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_catalogo_cajas_volumen`$$
CREATE PROCEDURE `sp_obtener_catalogo_cajas_volumen`()
BEGIN
    SELECT *, (largo * ancho * alto) as volumen_caja 
    FROM catalogo_cajas 
    ORDER BY volumen_caja DESC;
END
$$
DELIMITER ;

-- sp_obtener_catalogo_disponible.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_catalogo_disponible`$$
CREATE PROCEDURE `sp_obtener_catalogo_disponible`()
BEGIN
    SELECT id, nombre_caja, largo, ancho, alto, stock_disponible 
    FROM catalogo_cajas 
    WHERE stock_disponible > 0;
END
$$
DELIMITER ;

-- sp_obtener_catalogo_disponible_pallets.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_catalogo_disponible_pallets`$$
CREATE PROCEDURE `sp_obtener_catalogo_disponible_pallets`()
BEGIN
SELECT 
        id,
        nombre_pallet AS nombre_caja,
        largo,
        ancho,
        alto_maximo AS alto,
        peso_vacio AS peso_vacia,
        capacidad_peso_kg,
        stock_disponible
    FROM catalogo_pallets
    WHERE stock_disponible > 0;
END
$$
DELIMITER ;

-- sp_obtener_catalogo_pallets_volumen.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_catalogo_pallets_volumen`$$
CREATE PROCEDURE `sp_obtener_catalogo_pallets_volumen`()
BEGIN
    SELECT 
        id,
        nombre_pallet AS nombre,
        largo,
        ancho,
        alto_maximo AS alto,
        peso_vacio AS peso_vacia,
        capacidad_peso_kg
    FROM catalogo_pallets
    ORDER BY (largo * ancho * alto_maximo) DESC;
END
$$
DELIMITER ;

-- sp_obtener_choferes.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_choferes`$$
CREATE PROCEDURE `sp_obtener_choferes`()
BEGIN
    SELECT id, nombre, apellido 
    FROM operadores 
    WHERE tipo_empleado = 'chofer';
END
$$
DELIMITER ;

-- sp_obtener_content_por_id.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_content_por_id`$$
-- Un renglón de contenido por id.
CREATE PROCEDURE `sp_obtener_content_por_id`(IN p_content_id INT)
BEGIN
    SELECT id, product_sku, description, amount
    FROM content
    WHERE id = p_content_id;
END
$$
DELIMITER ;

-- sp_obtener_correo_vendedor_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_correo_vendedor_pedido`$$
-- Correo del vendedor activo del cliente del pedido (ignora ceros a la izquierda).
CREATE PROCEDURE `sp_obtener_correo_vendedor_pedido`(IN p_order_id INT)
BEGIN
    SELECT cv.correo_vendedor
    FROM orders o
    JOIN correos_vendedores cv
      ON TRIM(LEADING '0' FROM TRIM(o.numero_cliente)) = TRIM(LEADING '0' FROM TRIM(cv.numero_cliente))
    WHERE o.id = p_order_id
      AND cv.activo = 1
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_datos_envio.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_datos_envio`$$
CREATE PROCEDURE `sp_obtener_datos_envio`(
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
$$
DELIMITER ;

-- sp_obtener_datos_operador.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_datos_operador`$$
-- Datos de configuración de un operador (área, sucursal, tipo, impresoras). Genérico.
CREATE PROCEDURE `sp_obtener_datos_operador`(IN p_operador_id INT)
BEGIN
    SELECT id, nombre, apellido, area_asignada, sucursal,
           tipo_empleado, impresora, etiquetadora
    FROM operadores
    WHERE id = p_operador_id;
END
$$
DELIMITER ;

-- sp_obtener_detalle_pedido_ecommerce.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_detalle_pedido_ecommerce`$$
CREATE PROCEDURE `sp_obtener_detalle_pedido_ecommerce`(p_referencia VARCHAR(50))
BEGIN
    DECLARE p_order_id INT;

    -- Sintaxis correcta de MySQL: SELECT ... INTO variable
    SELECT id INTO p_order_id
    FROM orders
    WHERE referencia = p_referencia
    LIMIT 1;

    -- Datos generales del pedido
   SELECT 
    o.id,
    o.cliente,
    o.referencia,
    o.fecha_pedido,
    o.fecha_entrega,
    o.direccion_envio,
    o.factura,
    o.id_operador,
    CONCAT(op.nombre, ' ', op.apellido) AS operador
FROM orders o
LEFT JOIN operadores op 
    ON o.id_operador = op.id
WHERE o.id = p_order_id;

    -- Contenido del pedido
    SELECT 
   
    orden_surtido,
    product_sku,
    upc,
    description,
    amount
	FROM content
    WHERE id_order = p_order_id;

    -- Evidencias del pedido
    SELECT *
    FROM evidencias_pedido
    WHERE order_id = p_order_id;
END
$$
DELIMITER ;

-- sp_obtener_envios_locales.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_envios_locales`$$
CREATE PROCEDURE `sp_obtener_envios_locales`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        DATE_FORMAT(o.finished_at, '%d/%m/%Y') AS fecha,
        DATE_FORMAT(o.finished_at, '%h:%i %p') AS hora,
        o.orden_surtido,
        o.factura,
        o.cliente,
        COALESCE(
            (SELECT CONCAT_WS(' y ',
                CASE WHEN SUM(es_pallet = 1) > 0 THEN CONCAT(SUM(es_pallet = 1), ' Pallet(s)') ELSE NULL END,
                CASE WHEN SUM(es_pallet = 0 AND parent_bulto_id IS NULL) > 0 THEN CONCAT(SUM(es_pallet = 0 AND parent_bulto_id IS NULL), ' Caja(s)') ELSE NULL END
            )
            FROM pedido_cajas_surtido 
            WHERE id_order = o.id AND estado != 'CANCELADO'), 
        'Sin empaque') AS formato_envio,
        CONCAT(op.nombre, ' ', op.apellido) AS chofer_nombre,
        e.unidad_transporte AS unidad,
        o.status AS estado,
        IF((SELECT COUNT(*) FROM evidencias_pedido WHERE order_id = o.id) > 0, 1, 0) AS tiene_evidencia
    FROM orders o
    INNER JOIN envios e ON o.orden_surtido = e.orden_surtido
    LEFT JOIN operadores op ON e.operador_id = op.id
    WHERE e.paqueteria = 'local'
    AND o.status IN ('Entregado', 'Enviado', 'Surtido') 
    -- FILTRO ESTRICTO DE SUCURSAL
    AND (
        (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
        OR 
        (UPPER(TRIM(p_sucursal)) != 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
    )
    GROUP BY 
        o.id, o.orden_surtido, o.cliente, o.finished_at, o.status,
        op.nombre, op.apellido, e.unidad_transporte
    ORDER BY o.finished_at DESC;
END
$$
DELIMITER ;

-- sp_obtener_envios_paqueteria.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_envios_paqueteria`$$
CREATE PROCEDURE `sp_obtener_envios_paqueteria`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        DATE_FORMAT(o.finished_at, '%d/%m/%Y') AS fecha,
        DATE_FORMAT(o.finished_at, '%h:%i %p') AS hora,
        o.orden_surtido,
        o.factura,
        UPPER(e.paqueteria) AS paqueteria,
        COALESCE(GROUP_CONCAT(DISTINCT eg.guia SEPARATOR ', '), MAX(e.guia)) AS guia,
        o.cliente,
        COALESCE(
            (SELECT CONCAT_WS(' y ',
                CASE WHEN SUM(es_pallet = 1) > 0 THEN CONCAT(SUM(es_pallet = 1), ' Pallet(s)') ELSE NULL END,
                CASE WHEN SUM(es_pallet = 0 AND parent_bulto_id IS NULL) > 0 THEN CONCAT(SUM(es_pallet = 0 AND parent_bulto_id IS NULL), ' Caja(s)') ELSE NULL END
            )
            FROM pedido_cajas_surtido 
            WHERE id_order = o.id AND estado != 'CANCELADO'), 
        'Sin empaque') AS formato_envio,
        IF(
            (SELECT COUNT(id) 
             FROM pedido_cajas_surtido 
             WHERE id_order = o.id 
             AND parent_bulto_id IS NULL 
             AND guia_asignada IS NOT NULL 
             AND estado != 'CANCELADO') > 0, 
            1, 
            0
        ) AS guias_asignadas,
        IFNULL(CONCAT(op.nombre, ' ', op.apellido), UPPER(e.paqueteria)) AS chofer_nombre,
        e.unidad_transporte AS unidad,
        o.status AS estado,
        IF((SELECT COUNT(*) FROM evidencias_pedido WHERE order_id = o.id) > 0, 1, 0) AS tiene_evidencia
    FROM envios e
    INNER JOIN orders o ON e.orden_surtido = o.orden_surtido
    LEFT JOIN operadores op ON e.operador_id = op.id
    LEFT JOIN envios_guias eg ON eg.orden_surtido = o.orden_surtido
    WHERE e.paqueteria IN ('almex', 'estafeta', 'otro', 'paqueteria')
    AND o.status IN ('Surtido', 'Enviado', 'Entregado')
    -- FILTRO ESTRICTO DE SUCURSAL
    AND (
        (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
        OR 
        (UPPER(TRIM(p_sucursal)) != 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
    )
    GROUP BY 
        o.id, o.orden_surtido, o.factura, e.paqueteria, o.cliente, o.finished_at, o.status, op.nombre, op.apellido, e.unidad_transporte
    ORDER BY o.finished_at DESC;
END
$$
DELIMITER ;

-- sp_obtener_evidencia_por_id.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_evidencia_por_id`$$
-- Una evidencia por id, opcionalmente validando que pertenezca al operador.
CREATE PROCEDURE `sp_obtener_evidencia_por_id`(IN p_id INT, IN p_id_operador INT)
BEGIN
    -- p_id_operador: NULL para no restringir al dueño de la evidencia.
    SELECT id, order_id, ruta_archivo, tipo, fecha, id_operador
    FROM evidencias_pedido
    WHERE id = p_id
      AND (p_id_operador IS NULL OR id_operador = p_id_operador);
END
$$
DELIMITER ;

-- sp_obtener_evidencias_empaque.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_evidencias_empaque`$$
CREATE PROCEDURE `sp_obtener_evidencias_empaque`(IN p_orden_surtido INT)
BEGIN
    SELECT ep.tipo, ep.ruta_archivo
    FROM evidencias_pedido ep
    INNER JOIN orders o ON o.id = ep.order_id
    WHERE o.orden_surtido = p_orden_surtido
      AND ep.tipo IN ('ANTES_PESO', 'DESPUES_PESO');
END
$$
DELIMITER ;

-- sp_obtener_historial_puntos.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_historial_puntos`$$
CREATE PROCEDURE `sp_obtener_historial_puntos`()
BEGIN
    SELECT 
        o.nombre,
        o.apellido,
        hp.periodo_inicio,
        hp.periodo_fin,
        hp.puntaje_periodo,
        hp.puntaje_acumulado
    FROM historial_puntos hp
    INNER JOIN operadores o ON hp.id_operador = o.id
    ORDER BY hp.fecha_registro DESC; -- Trae los registros más recientes primero
END
$$
DELIMITER ;

-- sp_obtener_incidencia_envio.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_incidencia_envio`$$
-- Incidencia de envío de un pedido (máx. una por orden).
CREATE PROCEDURE `sp_obtener_incidencia_envio`(IN p_order_id INT)
BEGIN
    SELECT order_id, descripcion, created_at, ruta_archivo
    FROM envios_incidencias
    WHERE order_id = p_order_id;
END
$$
DELIMITER ;

-- sp_obtener_incidencias_paginado.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_incidencias_paginado`$$
CREATE PROCEDURE `sp_obtener_incidencias_paginado`(
    IN p_limit INT,
    IN p_offset INT,
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        o.id,
        o.orden_surtido,
        o.cliente,
        DATE_FORMAT(o.fecha_pedido, '%d/%m/%Y %H:%i') AS fecha_pedido,
        COUNT(oi.id) AS total_incidencias,
        GROUP_CONCAT(DISTINCT oi.tipo SEPARATOR ', ') AS incidencias,
        GROUP_CONCAT(DISTINCT oi.area_responsable SEPARATOR ', ') AS areas_responsables
    FROM orders o
    INNER JOIN order_incidencias oi ON o.id = oi.order_id
    WHERE 
        (
            UPPER(TRIM(p_sucursal)) = 'TODAS'
            OR (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR (UPPER(TRIM(p_sucursal)) NOT IN ('CDMX', 'TODAS') AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    GROUP BY 
        o.id, o.orden_surtido, o.cliente, o.fecha_pedido
    ORDER BY o.fecha_pedido DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_obtener_incidencias_parcial.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_incidencias_parcial`$$
CREATE PROCEDURE `sp_obtener_incidencias_parcial`(
    IN p_order_id INT
)
BEGIN
    -- Incidencias de orden
    SELECT tipo, descripcion, created_at
    FROM order_incidencias
    WHERE order_id = p_order_id
      AND tipo <> 'Cancelacion Cliente'
    ORDER BY created_at ASC;

    -- Incidencias de producto
    SELECT sku, series_code, tipo, descripcion, created_at
    FROM product_incidencias
    WHERE order_id = p_order_id
      AND tipo <> 'Cancelacion Cliente'
    ORDER BY created_at ASC;

END
$$
DELIMITER ;

-- sp_obtener_incidencias_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_incidencias_pedido`$$
CREATE PROCEDURE `sp_obtener_incidencias_pedido`(IN p_order_id INT)
BEGIN
    SELECT 
        tipo,
        descripcion,
        created_at
    FROM order_incidencias
    WHERE order_id = p_order_id
    ORDER BY created_at DESC;
END
$$
DELIMITER ;

-- sp_obtener_incidencias_producto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_incidencias_producto`$$
CREATE PROCEDURE `sp_obtener_incidencias_producto`(IN p_order_id int)
BEGIN
    SELECT *
    FROM product_incidencias
    WHERE order_id = p_order_id
    ORDER BY created_at DESC;
END
$$
DELIMITER ;

-- sp_obtener_info_packing_slip.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_info_packing_slip`$$
CREATE PROCEDURE `sp_obtener_info_packing_slip`(IN p_id_pedido_caja INT)
BEGIN
    SELECT 
        o.orden_surtido, 
        o.cliente, 
        o.direccion_envio, 
        o.warehouse, 
        o.grupo_almacen,
        
        --  NUMERO DE CAJA / PALLET (secuencial dentro de su grupo)
        (
            SELECT COUNT(*) 
            FROM pedido_cajas_surtido p2 
            WHERE p2.id_order = pcs.id_order 
              AND p2.es_pallet = pcs.es_pallet 
              AND (
                    -- mismo nivel (raíz)
                    (pcs.parent_bulto_id IS NULL AND p2.parent_bulto_id IS NULL)
                    -- o mismo pallet
                    OR (pcs.parent_bulto_id IS NOT NULL AND p2.parent_bulto_id = pcs.parent_bulto_id)
                  )
              AND p2.id <= pcs.id
        ) AS numero_caja,
           
        pcs.es_pallet, 
        pcs.modo_libre,
        
        CONCAT(op.nombre, ' ', op.apellido) AS nombre_operador,
        
        COALESCE(cc.nombre_caja, cp.nombre_pallet, 'Contenedor') AS nombre_caja,
        
        -- TOTAL CORRECTO (clave del fix)
        (
            SELECT COUNT(*) 
            FROM pedido_cajas_surtido p2
            WHERE p2.id_order = pcs.id_order
              AND p2.estado != 'CANCELADO'
              AND (
                    -- Caso 1: contenedor raíz (cajas o pallets independientes)
                    (pcs.parent_bulto_id IS NULL AND p2.parent_bulto_id IS NULL AND p2.es_pallet = pcs.es_pallet)
                    
                    OR
                    
                    -- Caso 2: cajas dentro del mismo pallet
                    (pcs.parent_bulto_id IS NOT NULL AND p2.parent_bulto_id = pcs.parent_bulto_id AND p2.es_pallet = 0)
                  )
        ) AS total_cajas

    FROM pedido_cajas_surtido pcs
    JOIN orders o ON pcs.id_order = o.id
    LEFT JOIN operadores op ON o.id_operador = op.id
    LEFT JOIN catalogo_cajas cc 
        ON pcs.id_catalogo_caja = cc.id AND pcs.es_pallet = 0
    LEFT JOIN catalogo_pallets cp 
        ON pcs.id_catalogo_caja = cp.id AND pcs.es_pallet = 1
        
    WHERE pcs.id = p_id_pedido_caja;

END
$$
DELIMITER ;

-- sp_obtener_info_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_info_pedido`$$
CREATE PROCEDURE `sp_obtener_info_pedido`(IN p_order_id INT)
BEGIN
    SELECT 
        o.cliente, 
        IFNULL(r.tipo_envio, 'cajas') AS tipo_envio
    FROM orders o
    LEFT JOIN reglas_envio_clientes r 
        ON o.cliente = r.nombre_cliente
    WHERE o.id = p_order_id;
END
$$
DELIMITER ;

-- sp_obtener_operador_login.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_operador_login`$$
-- Operador activo por correo (incluye el hash para verificarlo en la app).
CREATE PROCEDURE `sp_obtener_operador_login`(IN p_correo VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT *
    FROM operadores
    WHERE correo = p_correo
      AND activo = 1
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_operador_por_id.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_operador_por_id`$$
CREATE PROCEDURE `sp_obtener_operador_por_id`(IN p_id INT)
BEGIN
    SELECT id, nombre, apellido, correo
    FROM operadores
    WHERE id = p_id;
END
$$
DELIMITER ;

-- sp_obtener_pallet_por_defecto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_pallet_por_defecto`$$
CREATE PROCEDURE `sp_obtener_pallet_por_defecto`()
BEGIN
    SELECT id, peso_vacio
    FROM catalogo_pallets
    ORDER BY (largo * ancho * alto_maximo) DESC
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_pedido_por_id.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_pedido_por_id`$$
-- Pedido completo por id interno. Genérico.
CREATE PROCEDURE `sp_obtener_pedido_por_id`(IN p_order_id INT)
BEGIN
    SELECT o.*, (o.status + 0) AS status_index
    FROM orders o
    WHERE o.id = p_order_id;
END
$$
DELIMITER ;

-- sp_obtener_pedido_por_orden_surtido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_pedido_por_orden_surtido`$$
-- Pedido completo por número de orden de surtido. Genérico.
CREATE PROCEDURE `sp_obtener_pedido_por_orden_surtido`(IN p_orden_surtido VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT o.*, (o.status + 0) AS status_index
    FROM orders o
    WHERE o.orden_surtido = p_orden_surtido
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_pedidos_ecommerce.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_pedidos_ecommerce`$$
CREATE PROCEDURE `sp_obtener_pedidos_ecommerce`()
BEGIN
    SELECT 
        id,
        cliente,
        referencia
    FROM orders
    WHERE numero_cliente IN ('00936', '00970', '05633', '05792', '04710','07457','00764')
    ORDER BY fecha_pedido DESC;
END
$$
DELIMITER ;

-- sp_obtener_pedidos_logistica.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_pedidos_logistica`$$
CREATE PROCEDURE `sp_obtener_pedidos_logistica`(
    IN p_sucursal VARCHAR(50)
)
BEGIN
    SELECT 
        o.orden_surtido,
        o.factura,
        o.cliente,
        o.direccion_envio,
        o.fecha_entrega,
        o.created_at,
        o.finished_at,
        o.status,
        e.paqueteria AS paqueteria_asignada,
        COALESCE(
            NULLIF(
                CONCAT_WS(' y ',
                    CASE WHEN SUM(CASE WHEN pcs.es_pallet = 1 THEN 1 ELSE 0 END) > 0 
                    THEN CONCAT(SUM(CASE WHEN pcs.es_pallet = 1 THEN 1 ELSE 0 END), IF(SUM(CASE WHEN pcs.es_pallet = 1 THEN 1 ELSE 0 END) = 1, ' Pallet', ' Pallets')) ELSE NULL END,
                    CASE WHEN SUM(CASE WHEN pcs.es_pallet = 0 AND pcs.parent_bulto_id IS NULL THEN 1 ELSE 0 END) > 0 
                    THEN CONCAT(SUM(CASE WHEN pcs.es_pallet = 0 AND pcs.parent_bulto_id IS NULL THEN 1 ELSE 0 END), IF(SUM(CASE WHEN pcs.es_pallet = 0 AND pcs.parent_bulto_id IS NULL THEN 1 ELSE 0 END) = 1, ' Caja', ' Cajas')) ELSE NULL END
                ), 
            ''), 
        'Sin empaque') AS volumen
    FROM orders o
    LEFT JOIN pedido_cajas_surtido pcs 
        ON o.id = pcs.id_order 
        AND pcs.estado != 'CANCELADO'
    LEFT JOIN envios e 
        ON o.orden_surtido = e.orden_surtido
    WHERE o.status IN ('En curso', 'Surtido')
      AND (o.finished_at >= '2026-07-29' OR o.finished_at IS NULL)
      AND (o.created_at >= '2026-07-29' OR o.created_at IS NULL)
      AND (o.finished_at >= DATE_SUB(NOW(), INTERVAL 2 WEEK) OR o.finished_at IS NULL)
      AND (o.tipo_origen != 'ecommerce' OR o.tipo_origen IS NULL)
      AND (o.numero_cliente NOT IN ('00990','00936', '00970', '05633', '05792', '04710', '07457') OR o.numero_cliente IS NULL)
      AND (
            LOWER(o.cliente) NOT LIKE '%mercado%'
        AND LOWER(o.cliente) NOT LIKE '%distribuidor%'
        AND LOWER(o.cliente) NOT LIKE '%amazon%'
        AND LOWER(o.cliente) NOT LIKE '%shopify%'
      )
      -- FILTRO ESTRICTO POR SUCURSAL (Sin opción de anulación)
      AND (
            (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR 
            (UPPER(TRIM(p_sucursal)) != 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
      )
    GROUP BY  
        o.id, o.orden_surtido, o.factura, o.cliente, o.direccion_envio, 
        o.fecha_entrega, o.finished_at, o.status, e.paqueteria
    ORDER BY o.finished_at DESC;
END
$$
DELIMITER ;

-- sp_obtener_pendientes_resurtir.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_pendientes_resurtir`$$
CREATE PROCEDURE `sp_obtener_pendientes_resurtir`()
BEGIN
	SELECT 
        o.id,
        o.cliente,
        CONCAT(op.nombre, ' ', op.apellido) AS operador,
        o.orden_surtido,
        o.status,
        o.finished_at AS fecha_cierre,
        o.fecha_pedido,
        ar.autorizado,
        ar.autorizado_por,
        ar.comentario,
        ar.fecha_autorizacion
    FROM orders o
    INNER JOIN operadores op 
        ON op.id = o.id_operador
    LEFT JOIN autorizaciones_resurtido ar
        ON ar.order_id = o.id
    WHERE o.status NOT IN ('Cancelado');

END
$$
DELIMITER ;

-- sp_obtener_productos_para_cubicaje.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_productos_para_cubicaje`$$
CREATE PROCEDURE `sp_obtener_productos_para_cubicaje`(IN p_order_id INT)
BEGIN
    SELECT c.id, c.amount, p.upc, p.name_product, p.sku, p.peso_producto,
           (CAST(p.medida_largo_producto AS DECIMAL(10,2)) * CAST(p.medida_ancho_producto AS DECIMAL(10,2)) * CAST(p.medida_alto_producto AS DECIMAL(10,2))) as vol_unitario,
           p.medida_largo_producto, p.medida_ancho_producto, p.medida_alto_producto
    FROM content c
    JOIN products p ON c.upc = p.upc
    WHERE c.id_order = p_order_id
    ORDER BY vol_unitario DESC;
END
$$
DELIMITER ;

-- sp_obtener_puntaje_operadores.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_puntaje_operadores`$$
CREATE PROCEDURE `sp_obtener_puntaje_operadores`()
BEGIN
    SELECT nombre, apellido, puntaje_total
    FROM operadores
    WHERE area_asignada = "EMPAQUE" and puntaje_total > 0
    order by puntaje_total desc;
END
$$
DELIMITER ;

-- sp_obtener_puntaje_por_sku.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_puntaje_por_sku`$$
-- Valor de puntaje de un producto por SKU.
CREATE PROCEDURE `sp_obtener_puntaje_por_sku`(IN p_sku VARCHAR(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT pu.puntaje_val
    FROM puntaje pu
    INNER JOIN products p ON pu.id_product = p.id
    WHERE p.sku = p_sku;
END
$$
DELIMITER ;

-- sp_obtener_refresh_token.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_refresh_token`$$
CREATE PROCEDURE `sp_obtener_refresh_token`(
    IN p_user_type VARCHAR(20),
    IN p_user_id INT
)
BEGIN
    SELECT refresh_token, expires_at
    FROM api_tokens
    WHERE user_type = p_user_type
    AND user_id = p_user_id;
END
$$
DELIMITER ;

-- sp_obtener_registro_por_serie.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_registro_por_serie`$$
-- Ubicación (caja, UPC) de una serie dentro de un pedido.
CREATE PROCEDURE `sp_obtener_registro_por_serie`(IN p_series_code VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_order_id INT)
BEGIN
    SELECT id_pedido_caja, upc
    FROM registration
    WHERE series_code = p_series_code
      AND order_id = p_order_id;
END
$$
DELIMITER ;

-- sp_obtener_registros_por_caja_pdf.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_registros_por_caja_pdf`$$
CREATE PROCEDURE `sp_obtener_registros_por_caja_pdf`(
    IN p_id_pedido_caja INT
)
BEGIN
    DECLARE v_es_pallet INT;
    DECLARE v_modo_libre INT;
    DECLARE v_order_id INT;

    -- 1. Descubrimos el tipo de contenedor, su modo y a que pedido pertenece
    SELECT es_pallet, modo_libre, id_order
    INTO v_es_pallet, v_modo_libre, v_order_id
    FROM pedido_cajas_surtido
    WHERE id = p_id_pedido_caja;

    -- REGLA 1 (Idea 2): Si es un PALLET y viene del MODO SUGERIDO (Padre e hijo)
    IF v_es_pallet = 1 AND v_modo_libre = 0 THEN
        -- En lugar de articulos, listamos las CAJAS (LPNs) que van en su interior
        SELECT
            CONCAT('LPN-', numero_caja) AS sku,
            'Caja Consolidada' AS descripcion,
            1 AS piezas
        FROM pedido_cajas_surtido
        WHERE id_order = v_order_id AND es_pallet = 0 AND estado != 'CANCELADO';

    -- REGLA 2: Si es CAJA normal, o un PALLET del MODO LIBRE (caja gigante)
    ELSE
        -- CORRECCION: Cruzamos registration con products usando el UPC real
        SELECT
            p.sku AS sku,
            p.name_product AS descripcion,
            COUNT(r.id) AS piezas
        FROM registration r
        INNER JOIN products p ON r.upc = p.upc
        WHERE r.id_pedido_caja = p_id_pedido_caja
          AND r.status = 'Surtido'
        GROUP BY p.sku, p.name_product
        ORDER BY p.sku;
    END IF;

END
$$
DELIMITER ;

-- sp_obtener_siguiente_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_siguiente_caja`$$
CREATE PROCEDURE `sp_obtener_siguiente_caja`(IN p_order_id INT)
BEGIN
    SELECT 
        pcs.id, pcs.id_order, pcs.orden_surtido, pcs.id_caja_master, pcs.id_catalogo_caja,
        pcs.total_esperado, pcs.peso_esperado, pcs.estado, pcs.es_pallet, pcs.modo_libre, pcs.parent_bulto_id,

        -- Contador separado para la pantalla
        (SELECT COUNT(*) FROM pedido_cajas_surtido p2 
         WHERE p2.id_order = pcs.id_order 
           AND p2.es_pallet = pcs.es_pallet 
           AND p2.id <= pcs.id) AS numero_caja,
        
        COALESCE(cc.nombre_caja, cp.nombre_pallet) AS nombre_caja,
        COALESCE(cc.largo, cp.largo) AS largo, 
        COALESCE(cc.ancho, cp.ancho) AS ancho, 
        COALESCE(cc.alto, cp.alto_maximo) AS alto, 
        COALESCE(cc.peso_vacia, cp.peso_vacio) AS peso_vacia
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_catalogo_caja = cc.id AND pcs.es_pallet = 0
    LEFT JOIN catalogo_pallets cp ON pcs.id_catalogo_caja = cp.id AND pcs.es_pallet = 1
    WHERE pcs.id_order = p_order_id 
      AND pcs.estado = 'ABIERTA' 
      AND (SELECT COUNT(*) FROM registration WHERE id_pedido_caja = pcs.id) < pcs.total_esperado
    ORDER BY (pcs.parent_bulto_id IS NOT NULL) DESC, pcs.id ASC
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_siguiente_caja_cerrada.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_siguiente_caja_cerrada`$$
CREATE PROCEDURE `sp_obtener_siguiente_caja_cerrada`(
    IN p_order_id INT
)
BEGIN
    SELECT pcs.*, cc.largo, cc.ancho, cc.alto 
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_caja_master = cc.id
    WHERE pcs.id_order = p_order_id AND pcs.estado = 'CERRADA' 
    ORDER BY pcs.numero_caja ASC LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_solicitud_pendiente.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_solicitud_pendiente`$$
CREATE PROCEDURE `sp_obtener_solicitud_pendiente`(
    IN p_order_id INT
)
BEGIN
    SELECT id 
    FROM solicitudes_autorizacion 
    WHERE order_id = p_order_id 
      AND estado = 'Pendiente' 
    ORDER BY id DESC 
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_solicitudes_pendientes.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_solicitudes_pendientes`$$
CREATE PROCEDURE `sp_obtener_solicitudes_pendientes`()
BEGIN
    SELECT 
        o.id,
        o.cliente,
        CONCAT(op.nombre, ' ', op.apellido) AS operador,
        o.orden_surtido,
        o.status,
        o.finished_at AS fecha_cierre,
        o.fecha_pedido,
        ar.autorizado,
        ar.autorizado_por,
        ar.comentario,
        ar.fecha_autorizacion
    FROM orders o
    INNER JOIN operadores op 
        ON op.id = o.id_operador
    LEFT JOIN autorizaciones_resurtido ar
        ON ar.order_id = o.id
    WHERE o.status NOT IN ('Cancelado');
END
$$
DELIMITER ;

-- sp_obtener_sucursal_admin.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_sucursal_admin`$$
-- Sucursal asignada a un administrador.
CREATE PROCEDURE `sp_obtener_sucursal_admin`(IN p_admin_id INT)
BEGIN
    SELECT sucursal
    FROM administradores
    WHERE id = p_admin_id;
END
$$
DELIMITER ;

-- sp_obtener_todas_cajas_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_todas_cajas_pedido`$$
CREATE PROCEDURE `sp_obtener_todas_cajas_pedido`(IN p_order_id INT)
BEGIN
    SELECT 
        id, 
        numero_caja, 
        es_pallet
    FROM pedido_cajas_surtido 
    WHERE id_order = p_order_id 
      AND estado != 'VALIDADA'; 
END
$$
DELIMITER ;

-- sp_obtener_todas_incidencias_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_todas_incidencias_pedido`$$
CREATE PROCEDURE `sp_obtener_todas_incidencias_pedido`()
BEGIN
    SELECT 
        id,
        order_id,
        tipo,
        descripcion,
        created_at
    FROM order_incidencias
    ORDER BY created_at DESC;
END
$$
DELIMITER ;

-- sp_obtener_todas_incidencias_producto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_todas_incidencias_producto`$$
CREATE PROCEDURE `sp_obtener_todas_incidencias_producto`()
BEGIN
    SELECT 
        id,
        order_id,
        orden_surtido,  
        sku,
        series_code,
        tipo,
        descripcion,
        created_at
    FROM product_incidencias
    ORDER BY created_at DESC;
END
$$
DELIMITER ;

-- sp_obtener_todos_registros.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_todos_registros`$$
CREATE PROCEDURE `sp_obtener_todos_registros`(in p_order_id int)
BEGIN
	SELECT 
        r.upc, 
        p.name_product, -- Nombre del producto
        p.sku,
        r.series_code, 
        r.created_at, 
        r.`status`,
        pcs.numero_caja,
        pcs.es_pallet
    FROM registration r
    LEFT JOIN pedido_cajas_surtido pcs 
        ON r.id_pedido_caja = pcs.id
    LEFT JOIN products p 
        ON r.upc = p.upc -- Relación con products
    WHERE r.order_id = p_order_id
    ORDER BY r.created_at DESC;
END
# Nos da todos los registros que tiene una orden ordenados por la fecha de creación
$$
DELIMITER ;

-- sp_obtener_ultima_auditoria_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_ultima_auditoria_pedido`$$
-- Última auditoría registrada de un pedido.
CREATE PROCEDURE `sp_obtener_ultima_auditoria_pedido`(IN p_order_id INT)
BEGIN
    SELECT id, motivo, fecha_modificacion
    FROM auditorias_modificaciones
    WHERE order_id = p_order_id
    ORDER BY fecha_modificacion DESC
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_ultima_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_ultima_caja`$$
CREATE PROCEDURE `sp_obtener_ultima_caja`(
	IN p_order_id INT,
    IN p_es_pallet TINYINT(1) -- <--- NUEVO PARÁMETRO
)
BEGIN
    SELECT numero_caja, id_caja_master, orden_surtido 
    FROM pedido_cajas_surtido 
    WHERE id_order = p_order_id 
      AND es_pallet = p_es_pallet -- <--- FILTRAMOS POR TIPO
    ORDER BY numero_caja DESC 
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_obtener_upc_libre.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_upc_libre`$$
CREATE PROCEDURE `sp_obtener_upc_libre`(IN p_order_id INT)
BEGIN
SELECT 
        c.upc, 
        SUM(c.amount) AS cantidad_total,
        IFNULL(
            (SELECT COUNT(*) 
             FROM registration r 
             WHERE r.order_id = p_order_id 
             AND r.upc = c.upc 
             AND r.status = 'Surtido'), 
        0) AS escaneados,
        SUM(c.amount) - IFNULL(
            (SELECT COUNT(*) 
             FROM registration r 
             WHERE r.order_id = p_order_id 
             AND r.upc = c.upc 
             AND r.status = 'Surtido'), 
        0) AS faltantes
    FROM content c
    WHERE c.id_order = p_order_id
    GROUP BY c.upc
    HAVING faltantes > 0;
END
$$
DELIMITER ;

-- sp_obtener_upc_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_obtener_upc_pedido`$$
CREATE PROCEDURE `sp_obtener_upc_pedido`(IN p_id_pedido_caja INT)
BEGIN

    SELECT
        c.upc,
        SUM(c.amount) AS cantidad_total,
        COALESCE(SUM(r.escaneados),0) AS escaneados,
        GREATEST(SUM(c.amount) - COALESCE(SUM(r.escaneados),0),0) AS faltantes

    FROM content c

    LEFT JOIN (
        SELECT
            upc,
            id_pedido_caja,
            COUNT(*) escaneados
        FROM registration
        WHERE status = 'Surtido'
        GROUP BY upc, id_pedido_caja
    ) r 
        ON r.upc = c.upc
        AND r.id_pedido_caja = c.id_pedido_caja

    WHERE EXISTS (
        SELECT 1
        FROM pedido_cajas_surtido pcs
        WHERE pcs.id = c.id_pedido_caja
        AND (
            pcs.id = p_id_pedido_caja
            OR pcs.parent_bulto_id = p_id_pedido_caja
        )
    )

    GROUP BY c.upc
    HAVING faltantes > 0
    ORDER BY c.upc;

END
$$
DELIMITER ;

-- sp_operador_ver_pedidos_resumen.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_operador_ver_pedidos_resumen`$$
CREATE PROCEDURE `sp_operador_ver_pedidos_resumen`(
    IN p_area VARCHAR(20),
    IN p_sucursal VARCHAR(50),
    IN p_clientes_express JSON   -- arreglo JSON de números de cliente express (CLIENTES_EXPRESS del .env)
)
BEGIN
    SELECT
        o.id AS order_id,
        o.orden_surtido,
        o.cliente,
        o.numero_cliente,
        o.referencia,
        o.status,
        o.fecha_pedido,
        o.auditado,
        sa.id AS solicitud_id,
        sa.estado,
        sa.fecha_creacion,
        sa.fecha_autorizacion,
        sa.autorizado_por,
        (SELECT COUNT(*) 
         FROM solicitudes_autorizacion sa_check 
         WHERE sa_check.order_id = o.id 
           AND sa_check.estado = 'Pendiente'
           AND sa_check.status_solicitado IS NOT NULL) AS tiene_solicitud_pendiente
    FROM orders o
    LEFT JOIN solicitudes_autorizacion sa
        ON sa.id = (
            SELECT sa2.id
            FROM solicitudes_autorizacion sa2
            WHERE sa2.order_id = o.id
            ORDER BY sa2.fecha_creacion DESC
            LIMIT 1
        )
    WHERE
        o.fecha_pedido >= DATE_SUB(CURDATE(), INTERVAL 5 MONTH)
        AND o.status <> 'Surtiendo'
        AND (
            (p_area = 'Ambas')
            OR 
            (p_area = 'E-commerce' AND (
                IFNULL(JSON_CONTAINS(p_clientes_express, JSON_QUOTE(TRIM(LEADING '0' FROM TRIM(o.numero_cliente)))), 0) = 1
                OR LOWER(o.cliente) LIKE '%amazon%' 
                OR LOWER(o.cliente) LIKE '%mercado%' 
                OR LOWER(o.cliente) LIKE '%shopify%'
            ))
            OR 
            (p_area = 'General' AND NOT (
                IFNULL(JSON_CONTAINS(p_clientes_express, JSON_QUOTE(TRIM(LEADING '0' FROM TRIM(o.numero_cliente)))), 0) = 1
                OR LOWER(o.cliente) LIKE '%amazon%' 
                OR LOWER(o.cliente) LIKE '%mercado%' 
                OR LOWER(o.cliente) LIKE '%shopify%'
            ))
        )
        AND (
            (UPPER(TRIM(p_sucursal)) = 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) = 'ALMACENES MEXICO')
            OR
            (UPPER(TRIM(p_sucursal)) != 'CDMX' AND UPPER(IFNULL(o.grupo_almacen, '')) != 'ALMACENES MEXICO')
        )
    ORDER BY o.fecha_pedido DESC;
END
$$
DELIMITER ;

-- sp_pedidos_con_incidencias.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_pedidos_con_incidencias`$$
CREATE PROCEDURE `sp_pedidos_con_incidencias`()
BEGIN

    SELECT 
        o.id,
        o.orden_surtido,
        o.cliente,

        DATE_FORMAT(o.fecha_pedido, '%d/%m/%Y %H:%i') AS fecha_pedido,

        COUNT(oi.id) AS total_incidencias,

        GROUP_CONCAT(DISTINCT oi.tipo SEPARATOR ', ') AS incidencias,

        GROUP_CONCAT(DISTINCT oi.area_responsable SEPARATOR ', ') AS areas_responsables

    FROM orders o

    INNER JOIN order_incidencias oi 
        ON o.id = oi.order_id

    GROUP BY 
        o.id,
        o.orden_surtido,
        o.cliente,
        o.fecha_pedido

    ORDER BY o.fecha_pedido DESC;

END
$$
DELIMITER ;

-- sp_peso_caja_vacia.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_peso_caja_vacia`$$
CREATE PROCEDURE `sp_peso_caja_vacia`(IN p_id_catalogo_caja INT)
BEGIN
    SELECT IFNULL(peso_vacia, 0) AS p_peso_caja
    FROM catalogo_cajas
    WHERE id = p_id_catalogo_caja;
END
$$
DELIMITER ;

-- sp_peso_items_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_peso_items_caja`$$
CREATE PROCEDURE `sp_peso_items_caja`(IN p_id_pedido_caja INT)
BEGIN
    SELECT IFNULL(SUM(p.peso_producto),0) AS p_peso_items
    FROM registration r
    JOIN products p ON r.upc = p.upc
    WHERE r.id_pedido_caja = p_id_pedido_caja
    AND r.status = 'Surtido';
END
$$
DELIMITER ;

-- sp_peso_producto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_peso_producto`$$
CREATE PROCEDURE `sp_peso_producto`(IN p_upc VARCHAR(50))
BEGIN
    SELECT IFNULL(peso_producto, 0) AS p_peso_producto
    FROM products
    WHERE upc = p_upc;
END
$$
DELIMITER ;

-- sp_procesar_pieza_en_bulto.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_procesar_pieza_en_bulto`$$
CREATE PROCEDURE `sp_procesar_pieza_en_bulto`(
    IN p_id_content INT,
    IN p_master_id INT,
    IN p_id_bulto INT
)
BEGIN
    -- Simplemente vinculamos el registro existente a la caja y bulto
    UPDATE content 
    SET id_caja_master = p_master_id, 
        id_pedido_caja = p_id_bulto 
    WHERE id = p_id_content;
END
$$
DELIMITER ;

-- sp_productos_faltantes.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_productos_faltantes`$$
CREATE PROCEDURE `sp_productos_faltantes`(IN p_id_pedido_caja INT)
BEGIN
    IF EXISTS (SELECT id FROM pedido_cajas_surtido WHERE id = p_id_pedido_caja) THEN
        SELECT 
            pcs.id AS id_caja,
            -- CAMBIO: Usamos total_esperado de la tabla pcs en lugar de mb.pieces_per_box
            pcs.total_esperado, 
            COUNT(r.id) AS registros_escaneados,
            (pcs.total_esperado - COUNT(r.id)) AS faltantes
        FROM pedido_cajas_surtido pcs
        LEFT JOIN registration r ON r.id_pedido_caja = pcs.id 
        WHERE pcs.id = p_id_pedido_caja
        GROUP BY pcs.id, pcs.total_esperado; 
    ELSE
        SELECT "No existe la caja de pedido proporcionada" AS mensaje;
    END IF;
END
$$
DELIMITER ;

-- sp_rechazar_solicitud_status.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_rechazar_solicitud_status`$$
CREATE PROCEDURE `sp_rechazar_solicitud_status`(
    IN p_solicitud_id INT,
    IN p_admin_id INT
)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_status_anterior ENUM(
        'Pendiente',
        'En curso',
        'Surtido',
        'Surtido parcial',
        'Enviado',
        'Entregado',
        'Cancelado'
    );
    DECLARE v_status_pos INT;

    SELECT sa.order_id, sa.status_anterior
    INTO v_order_id, v_status_anterior
    FROM solicitudes_autorizacion sa
    WHERE sa.id = p_solicitud_id
      AND sa.estado = 'Pendiente';

    IF v_order_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Solicitud no válida';
    END IF;

    -- Convertir ENUM a status_pos
    SET v_status_pos =
        CASE v_status_anterior
            WHEN 'Pendiente' THEN 1
            WHEN 'En curso' THEN 2
            WHEN 'Surtido' THEN 3
            WHEN 'Surtido parcial' THEN 4
            WHEN 'Enviado' THEN 5
            WHEN 'Entregado' THEN 6
            WHEN 'Cancelado' THEN 7
        END;

    -- Revertir usando TU SP
    CALL sp_modificar_status_pedido(v_order_id, v_status_pos);

    UPDATE solicitudes_autorizacion
    SET estado = 'Rechazado',
        fecha_autorizacion = NOW(),
        autorizado_por = p_admin_id
    WHERE id = p_solicitud_id;
END
$$
DELIMITER ;

-- sp_registrar_modificacion_auditoria.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_registrar_modificacion_auditoria`$$
CREATE PROCEDURE `sp_registrar_modificacion_auditoria`(
    IN p_order_id INT,
    IN p_id_admin INT,
    IN p_motivo VARCHAR(255)
)
BEGIN
    DECLARE v_id_auditoria INT;

    -- 1. Creamos el registro del evento
    INSERT INTO auditorias_modificaciones (order_id, id_admin, motivo)
    VALUES (p_order_id, p_id_admin, p_motivo);

    -- Obtenemos el ID que se acaba de crear
    SET v_id_auditoria = LAST_INSERT_ID();

    -- 2. Tomamos la "fotografía" copiando los datos actuales de 'content'
    INSERT INTO content_historico (id_auditoria, id_order, product_sku, description, amount_original)
    SELECT v_id_auditoria, id_order, product_sku, description, amount
    FROM content
    WHERE id_order = p_order_id;

    -- Devolvemos el ID de la auditoría por si el backend lo necesita
    SELECT v_id_auditoria AS id_auditoria;
END
$$
DELIMITER ;

-- sp_registrar_recepcion_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_registrar_recepcion_pedido`$$
-- Guarda quién recibió el pedido y la fecha de entrega.
CREATE PROCEDURE `sp_registrar_recepcion_pedido`(IN p_order_id INT, IN p_recibido_por VARCHAR(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    UPDATE orders
    SET recibido_por = p_recibido_por,
        fecha_entrega = NOW()
    WHERE id = p_order_id;
END
$$
DELIMITER ;

-- sp_registrar_serie.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_registrar_serie`$$
CREATE PROCEDURE `sp_registrar_serie`(
    IN p_order_id INT,
    IN p_id_pedido_caja INT,
    IN p_series_code VARCHAR(100),
    IN p_upc VARCHAR(20),
    IN p_status_pos INT
)
BEGIN
    DECLARE v_status ENUM('Surtido', 'No surtido');
    CASE p_status_pos
        WHEN 1 THEN SET v_status = 'Surtido';
        WHEN 2 THEN SET v_status = 'No surtido';
        ELSE SET v_status = 'Surtido';
    END CASE;
    
    INSERT INTO registration (order_id, id_pedido_caja, upc, series_code, `status`) 
    VALUES (p_order_id, p_id_pedido_caja, p_upc, p_series_code, v_status);
END
$$
DELIMITER ;

-- sp_solicitar_reapertura.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_solicitar_reapertura`$$
CREATE PROCEDURE `sp_solicitar_reapertura`(
    IN p_order_id INT,
    IN p_operador_id INT,
    IN p_motivo TEXT
)
BEGIN
    DECLARE v_status_actual VARCHAR(50);
    SELECT status INTO v_status_actual FROM orders WHERE id = p_order_id;

    -- Usamos status_solicitado = 99 como código interno para "Reabrir Caja"
    INSERT INTO solicitudes_autorizacion (
        order_id, operador_id, status_anterior, status_solicitado, motivo, estado
    ) VALUES (
        p_order_id, p_operador_id, v_status_actual, 99, p_motivo, 'Pendiente'
    );
END
$$
DELIMITER ;

-- sp_solicitar_resurtido_operador.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_solicitar_resurtido_operador`$$
CREATE PROCEDURE `sp_solicitar_resurtido_operador`(
    IN p_order_id INT,
    IN p_operador_id INT,
    IN p_motivo TEXT
)
BEGIN
    -- 1. Limpiamos cualquier autorización previa para ocultar botones
    DELETE FROM autorizaciones_resurtido WHERE order_id = p_order_id;

    -- 2. Aseguramos que el pedido se quede como Surtido Parcial
    UPDATE orders SET status = 'Surtido Parcial' WHERE id = p_order_id; 

    -- 3. Insertamos con el valor ENTERO 2 en status_solicitado
    INSERT INTO solicitudes_autorizacion (
        order_id,
        operador_id,
        status_anterior,
        status_solicitado, -- Esta columna es INT
        motivo,
        estado
    ) VALUES (
        p_order_id,
        p_operador_id,
        'Surtido Parcial',
        2, -- <--- Cambiado de 'Resurtido' a 2 (valor entero)
        p_motivo,
        'Pendiente'
    );
END
$$
DELIMITER ;

-- sp_sumar_puntaje_operador.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_sumar_puntaje_operador`$$
-- Suma puntos al operador; regresa cuántas filas se actualizaron.
CREATE PROCEDURE `sp_sumar_puntaje_operador`(IN p_operador_id INT, IN p_puntos INT)
BEGIN
    UPDATE operadores
    SET puntaje_total = COALESCE(puntaje_total, 0) + p_puntos
    WHERE id = p_operador_id;

    SELECT ROW_COUNT() AS filas_afectadas;
END
$$
DELIMITER ;

-- sp_sumar_tiempo_pausado.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_sumar_tiempo_pausado`$$
-- Acumula segundos de pausa en el cronómetro del pedido.
CREATE PROCEDURE `sp_sumar_tiempo_pausado`(IN p_order_id INT, IN p_segundos INT)
BEGIN
    UPDATE orders
    SET tiempo_pausado_segundos = tiempo_pausado_segundos + p_segundos
    WHERE id = p_order_id;
END
$$
DELIMITER ;

-- sp_tracking_buscar_ordenes.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_tracking_buscar_ordenes`$$
-- Página de órdenes del buscador de vendedores.
CREATE PROCEDURE `sp_tracking_buscar_ordenes`(IN p_q VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_q_orden INT, IN p_orden_surtido INT, IN p_grupo_almacen VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_status VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_fecha_inicio DATETIME, IN p_fecha_fin DATETIME, IN p_limit INT, IN p_offset INT)
BEGIN
    SELECT o.id, o.status, o.cliente, o.referencia, o.factura,
           o.orden_surtido, o.fecha_pedido, o.fecha_entrega,
           o.created_at, o.surtido_at, o.started_at, o.finished_at, o.enviado_at,
           o.tiempo_pausado_segundos, o.grupo_almacen, o.recibido_por,
           CONCAT_WS(' ', op.nombre, op.apellido) AS empacador
    FROM orders o
    LEFT JOIN operadores op ON op.id = o.id_operador
    WHERE (p_q IS NULL OR p_q = ''
           OR o.cliente        LIKE CONCAT('%', p_q, '%')
           OR o.referencia     LIKE CONCAT('%', p_q, '%')
           OR o.factura        LIKE CONCAT('%', p_q, '%')
           OR o.numero_cliente LIKE CONCAT('%', p_q, '%')
           OR o.orden_surtido IN (SELECT orden_surtido FROM envios_guias
                                  WHERE guia LIKE CONCAT('%', p_q, '%') COLLATE utf8mb4_general_ci)
           OR (p_q_orden IS NOT NULL AND o.orden_surtido = p_q_orden))
      AND (p_orden_surtido IS NULL OR o.orden_surtido = p_orden_surtido)
      AND (p_grupo_almacen IS NULL OR p_grupo_almacen = '' OR o.grupo_almacen = p_grupo_almacen)
      AND (p_status IS NULL OR p_status = '' OR o.status = p_status)
      AND o.fecha_pedido >= p_fecha_inicio
      AND (p_fecha_fin IS NULL OR o.fecha_pedido <= p_fecha_fin)
    ORDER BY o.fecha_pedido DESC
    LIMIT p_limit OFFSET p_offset;
END
$$
DELIMITER ;

-- sp_tracking_cajas_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_tracking_cajas_pedido`$$
-- Cajas/pallets de un pedido con su contenido.
CREATE PROCEDURE `sp_tracking_cajas_pedido`(IN p_order_id INT)
BEGIN
    SELECT
        pcs.id AS id_pedido_caja,
        pcs.numero_caja,
        pcs.es_pallet,
        pcs.parent_bulto_id,
        pcs.guia_asignada,
        cc.nombre_caja,
        cc.tipo_contenedor,
        cp.nombre_pallet,
        c.product_sku,
        c.description,
        SUM(c.amount) AS cantidad
    FROM content c
    JOIN pedido_cajas_surtido pcs ON c.id_pedido_caja = pcs.id
    LEFT JOIN catalogo_cajas cc
           ON COALESCE(pcs.id_catalogo_seleccionado, pcs.id_catalogo_caja) = cc.id AND pcs.es_pallet = 0
    LEFT JOIN catalogo_pallets cp
           ON COALESCE(pcs.id_catalogo_seleccionado, pcs.id_catalogo_caja) = cp.id AND pcs.es_pallet = 1
    WHERE c.id_order = p_order_id
    GROUP BY pcs.id, pcs.numero_caja, pcs.es_pallet, pcs.parent_bulto_id, pcs.guia_asignada,
             cc.nombre_caja, cc.tipo_contenedor, cp.nombre_pallet,
             c.product_sku, c.description
    ORDER BY pcs.numero_caja ASC;
END
$$
DELIMITER ;

-- sp_tracking_contar_ordenes.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_tracking_contar_ordenes`$$
-- Total de órdenes que cumplen los filtros del buscador de vendedores.
CREATE PROCEDURE `sp_tracking_contar_ordenes`(IN p_q VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_q_orden INT, IN p_orden_surtido INT, IN p_grupo_almacen VARCHAR(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_status VARCHAR(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci, IN p_fecha_inicio DATETIME, IN p_fecha_fin DATETIME)
BEGIN
    SELECT COUNT(DISTINCT o.id) AS total
    FROM orders o
    WHERE (p_q IS NULL OR p_q = ''
           OR o.cliente        LIKE CONCAT('%', p_q, '%')
           OR o.referencia     LIKE CONCAT('%', p_q, '%')
           OR o.factura        LIKE CONCAT('%', p_q, '%')
           OR o.numero_cliente LIKE CONCAT('%', p_q, '%')
           OR o.orden_surtido IN (SELECT orden_surtido FROM envios_guias
                                  WHERE guia LIKE CONCAT('%', p_q, '%') COLLATE utf8mb4_general_ci)
           OR (p_q_orden IS NOT NULL AND o.orden_surtido = p_q_orden))
      AND (p_orden_surtido IS NULL OR o.orden_surtido = p_orden_surtido)
      AND (p_grupo_almacen IS NULL OR p_grupo_almacen = '' OR o.grupo_almacen = p_grupo_almacen)
      AND (p_status IS NULL OR p_status = '' OR o.status = p_status)
      AND o.fecha_pedido >= p_fecha_inicio
      AND (p_fecha_fin IS NULL OR o.fecha_pedido <= p_fecha_fin);
END
$$
DELIMITER ;

-- sp_tracking_contenido_pedido.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_tracking_contenido_pedido`$$
-- Contenido agrupado por SKU/UPC de un pedido.
CREATE PROCEDURE `sp_tracking_contenido_pedido`(IN p_order_id INT)
BEGIN
    SELECT product_sku, upc, description, SUM(amount) AS cantidad
    FROM content
    WHERE id_order = p_order_id
    GROUP BY product_sku, upc, description;
END
$$
DELIMITER ;

-- sp_tracking_contenido_por_guia.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_tracking_contenido_por_guia`$$
-- Cajas y productos vinculados a una guía.
CREATE PROCEDURE `sp_tracking_contenido_por_guia`(IN p_guia VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    SELECT
        pcs.id AS id_pedido_caja,
        pcs.numero_caja,
        pcs.es_pallet,
        c.product_sku,
        c.description,
        SUM(c.amount) AS cantidad
    FROM pedido_cajas_surtido pcs
    JOIN content c ON c.id_pedido_caja = pcs.id
    WHERE pcs.guia_asignada = p_guia COLLATE utf8mb4_general_ci
    GROUP BY pcs.id, pcs.numero_caja, pcs.es_pallet, c.product_sku, c.description
    ORDER BY pcs.numero_caja, c.product_sku;
END
$$
DELIMITER ;

-- sp_tracking_detalle_incidencia_orden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_tracking_detalle_incidencia_orden`$$
-- Detalle de una incidencia de orden.
CREATE PROCEDURE `sp_tracking_detalle_incidencia_orden`(IN p_incidencia_id INT)
BEGIN
    SELECT oi.id, oi.order_id, oi.tipo, oi.area_responsable,
           oi.descripcion, oi.created_at,
           CONCAT_WS(' ', op.nombre, op.apellido) AS operador
    FROM order_incidencias oi
    LEFT JOIN operadores op ON op.id = oi.id_operador
    WHERE oi.id = p_incidencia_id;
END
$$
DELIMITER ;

-- sp_tracking_envio_orden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_tracking_envio_orden`$$
-- Datos de envío (paquetería/chofer) de una orden.
CREATE PROCEDURE `sp_tracking_envio_orden`(IN p_orden_surtido INT)
BEGIN
    SELECT e.paqueteria, e.guia, e.unidad_transporte,
           CONCAT_WS(' ', op.nombre, op.apellido) AS chofer
    FROM envios e
    LEFT JOIN operadores op ON op.id = e.operador_id
    WHERE e.orden_surtido = p_orden_surtido;
END
$$
DELIMITER ;

-- sp_tracking_incidencias_orden.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_tracking_incidencias_orden`$$
-- Incidencias registradas a nivel orden.
CREATE PROCEDURE `sp_tracking_incidencias_orden`(IN p_order_id INT)
BEGIN
    SELECT id, tipo, area_responsable, descripcion, created_at
    FROM order_incidencias
    WHERE order_id = p_order_id
    ORDER BY created_at;
END
$$
DELIMITER ;

-- sp_traer_evidencias_pdf.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_traer_evidencias_pdf`$$
CREATE PROCEDURE `sp_traer_evidencias_pdf`(
    IN p_order_id INT
)
BEGIN
    SELECT ruta_archivo
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND tipo = 'ANTES_PESO';
END
$$
DELIMITER ;

-- sp_traer_evidencias_pdf_despues.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_traer_evidencias_pdf_despues`$$
CREATE PROCEDURE `sp_traer_evidencias_pdf_despues`(
    IN p_order_id INT
)
BEGIN
    SELECT ruta_archivo
    FROM evidencias_pedido
    WHERE order_id = p_order_id
      AND tipo = 'DESPUES_PESO';
END
$$
DELIMITER ;

-- sp_traer_nombre_admin_por_order.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_traer_nombre_admin_por_order`$$
CREATE PROCEDURE `sp_traer_nombre_admin_por_order`(in p_order_id int)
BEGIN
SELECT
        so.order_id,
        a.nombre AS admin_nombre,
		a.apellido AS admin_apellido
    FROM solicitudes_autorizacion so
    LEFT JOIN administradores a ON so.autorizado_por = a.id
    WHERE so.order_id = p_order_id;
END
$$
DELIMITER ;

-- sp_validar_UPC_cantidad_en_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_validar_UPC_cantidad_en_caja`$$
CREATE PROCEDURE `sp_validar_UPC_cantidad_en_caja`(
    IN p_id_pedido_caja INT, 
    IN p_upc VARCHAR(50),
    IN p_cantidad_solicitada INT
)
BEGIN
    DECLARE v_cantidad_planeada INT DEFAULT 0;
    DECLARE v_cantidad_actual INT DEFAULT 0;
    DECLARE v_order_id INT;
    DECLARE v_modo_libre TINYINT(1);

    -- Saber si estamos en modo sugerido o modo libre
    SELECT id_order, modo_libre INTO v_order_id, v_modo_libre
    FROM pedido_cajas_surtido WHERE id = p_id_pedido_caja;

    IF v_modo_libre = 1 THEN
        -- MODO LIBRE: Validamos contra el TOTAL del pedido global
        SELECT IFNULL(SUM(amount), 0) INTO v_cantidad_planeada
        FROM content WHERE id_order = v_order_id AND upc = p_upc;

        SELECT COUNT(*) INTO v_cantidad_actual
        FROM registration WHERE order_id = v_order_id AND upc = p_upc AND status = 'Surtido';
    ELSE
        -- MODO SUGERIDO: Validamos solo lo asignado a esta caja específica
        SELECT IFNULL(SUM(amount), 0) INTO v_cantidad_planeada
        FROM content WHERE id_pedido_caja = p_id_pedido_caja AND upc = p_upc;

        SELECT COUNT(*) INTO v_cantidad_actual
        FROM registration WHERE id_pedido_caja = p_id_pedido_caja AND upc = p_upc AND status = 'Surtido';
    END IF;

    -- Respuestas para Python
    IF v_cantidad_planeada = 0 THEN
        SELECT 0 AS resultado, 'El producto no pertenece a este pedido o a esta caja específica.' AS mensaje;
    ELSEIF (v_cantidad_actual + p_cantidad_solicitada) <= v_cantidad_planeada THEN
        SELECT 1 AS resultado, 'OK' AS mensaje;
    ELSE
        SELECT 2 AS resultado, CONCAT('Límite excedido. Solo faltan ', (v_cantidad_planeada - v_cantidad_actual), ' pieza(s) de este producto.') AS mensaje;
    END IF;
END
$$
DELIMITER ;

-- sp_validar_UPC_en_caja.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_validar_UPC_en_caja`$$
-- Indica si un UPC pertenece a la caja (o al pedido, en modo libre).
CREATE PROCEDURE `sp_validar_UPC_en_caja`(IN p_id_pedido_caja INT, IN p_upc VARCHAR(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci)
BEGIN
    DECLARE v_order_id INT;
    DECLARE v_modo_libre TINYINT(1);

    SELECT id_order, modo_libre INTO v_order_id, v_modo_libre
    FROM pedido_cajas_surtido
    WHERE id = p_id_pedido_caja;

    -- Mismo criterio que sp_validar_UPC_cantidad_en_caja:
    -- modo libre valida contra todo el pedido; modo sugerido, contra la caja
    -- (o sus cajas hijas, si es un pallet).
    IF v_modo_libre = 1 THEN
        SELECT EXISTS (SELECT 1 FROM content
                       WHERE id_order = v_order_id AND upc = p_upc) AS valido;
    ELSE
        SELECT EXISTS (SELECT 1
                       FROM content c
                       JOIN pedido_cajas_surtido pcs ON pcs.id = c.id_pedido_caja
                       WHERE c.upc = p_upc
                         AND (pcs.id = p_id_pedido_caja OR pcs.parent_bulto_id = p_id_pedido_caja)) AS valido;
    END IF;
END
$$
DELIMITER ;

-- sp_validar_asignacion_chofer.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_validar_asignacion_chofer`$$
CREATE PROCEDURE `sp_validar_asignacion_chofer`(
    IN p_orden_surtido int,
    IN p_operador_id INT
)
BEGIN
    -- Validamos si existe el número de orden/factura asignado a este operador
    SELECT orden_surtido, operador_id
    FROM envios
    WHERE orden_surtido = p_orden_surtido
      AND operador_id = p_operador_id
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_validar_peso_caja_individual.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_validar_peso_caja_individual`$$
CREATE PROCEDURE `sp_validar_peso_caja_individual`(
    IN p_id_pedido_caja INT, 
    IN p_peso_real DECIMAL(10,2) -- Recibimos el peso como decimal exacto
)
BEGIN
    DECLARE v_peso_productos DECIMAL(10,2);
    DECLARE v_peso_caja_vacia DECIMAL(10,2);
    DECLARE v_peso_esperado DECIMAL(10,2);
    DECLARE v_numero_caja INT;
    DECLARE v_es_pallet TINYINT(1);

    -- 1. Buscamos el peso de la caja vacía y si es pallet
    SELECT cc.peso_vacia, pcs.numero_caja, pcs.es_pallet 
    INTO v_peso_caja_vacia, v_numero_caja, v_es_pallet 
    FROM pedido_cajas_surtido pcs
    LEFT JOIN catalogo_cajas cc ON pcs.id_catalogo_caja = cc.id 
    WHERE pcs.id = p_id_pedido_caja;

    -- 2. Sumamos el peso de los productos que se metieron en ESTA caja
    SELECT SUM(p.peso_producto)
    INTO v_peso_productos
    FROM registration r
    INNER JOIN products p ON p.upc = r.upc
    WHERE r.id_pedido_caja = p_id_pedido_caja 
      AND r.status = 'Surtido';

    -- 3. Cálculo final: Peso de Productos + Peso de la Caja elegida
    SET v_peso_esperado = IFNULL(v_peso_productos, 0.000) + IFNULL(v_peso_caja_vacia, 0.000);

    -- 4. Resultado para la App
    SELECT 
        v_numero_caja AS numero_caja,
        v_es_pallet AS es_pallet, 
        p_peso_real AS peso_real,
        v_peso_esperado AS peso_esperado,
        (p_peso_real - v_peso_esperado) AS diferencia,
        CASE 
            -- Aumenté un poco el margen de tolerancia a 0.250 gramos por la caja de cartón y emplaye
            WHEN ABS(p_peso_real - v_peso_esperado) <= 0.250 THEN 'OK' 
            ELSE 'ERROR'
        END AS resultado;
END
$$
DELIMITER ;

-- sp_verificar_solicitud_aprobada.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_verificar_solicitud_aprobada`$$
CREATE PROCEDURE `sp_verificar_solicitud_aprobada`(
    IN p_order_id INT
)
BEGIN
    SELECT tipo_permiso 
    FROM autorizaciones_resurtido 
    WHERE order_id = p_order_id AND autorizado = 'autorizado'
    LIMIT 1;
END
$$
DELIMITER ;

-- sp_vincular_contenido_master_box.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_vincular_contenido_master_box`$$
CREATE PROCEDURE `sp_vincular_contenido_master_box`(IN p_id_caja_master INT, IN p_id_content INT)
BEGIN
    UPDATE content SET id_caja_master = p_id_caja_master WHERE id = p_id_content;
END
$$
DELIMITER ;

-- sp_vincular_todas_las_filas_modo_libre.sql
DELIMITER $$
DROP PROCEDURE IF EXISTS `sp_vincular_todas_las_filas_modo_libre`$$
CREATE PROCEDURE `sp_vincular_todas_las_filas_modo_libre`(    
	IN p_bulto_id INT,
    IN p_master_id INT,
    IN p_order_id INT)
BEGIN
UPDATE content 
    SET id_pedido_caja = p_bulto_id, id_caja_master = p_master_id
    WHERE id_order = p_order_id;
END
$$
DELIMITER ;

-- ev_actualizacion_diaria_puntos.sql
DROP EVENT IF EXISTS `ev_actualizacion_diaria_puntos`;
DELIMITER //

-- Es buena práctica eliminar el evento anterior antes de crearlo de nuevo
DROP EVENT IF EXISTS ev_actualizacion_diaria_puntos //

CREATE EVENT ev_actualizacion_diaria_puntos
ON SCHEDULE EVERY 1 DAY
STARTS CONCAT(CURRENT_DATE, ' 23:55:00')
DO
BEGIN
    DECLARE v_inicio DATE;
    DECLARE v_fin DATE;
    
    -- Determinar dinámicamente el inicio y fin del periodo en formato DATE
    -- (Del 15 del mes actual/anterior al 14 del mes siguiente/actual)
    IF DAY(CURRENT_DATE) >= 15 THEN
        SET v_inicio = CAST(DATE_FORMAT(CURRENT_DATE, '%Y-%m-15') AS DATE);
        SET v_fin = CAST(DATE_FORMAT(DATE_ADD(CURRENT_DATE, INTERVAL 1 MONTH), '%Y-%m-14') AS DATE);
    ELSE
        SET v_inicio = CAST(DATE_FORMAT(DATE_SUB(CURRENT_DATE, INTERVAL 1 MONTH), '%Y-%m-15') AS DATE);
        SET v_fin = CAST(DATE_FORMAT(CURRENT_DATE, '%Y-%m-14') AS DATE);
    END IF;

    -- 1. Si es un nuevo periodo o hay operadores nuevos, inserta su fila inicial
    INSERT INTO historial_puntos (id_operador, nombre_operador, periodo_inicio, periodo_fin, puntaje_periodo, puntaje_acumulado)
    SELECT 
        o.id,
        CONCAT(o.nombre, ' ', o.apellido), 
        v_inicio,
        v_fin,
        0.00,
        COALESCE((
            SELECT hp.puntaje_acumulado 
            FROM historial_puntos hp 
            WHERE hp.id_operador = o.id 
            ORDER BY hp.id DESC 
            LIMIT 1
        ), 0)
    FROM operadores o
    WHERE o.activo = 1
      AND o.id NOT IN (
          SELECT id_operador 
          FROM historial_puntos 
          WHERE periodo_inicio = v_inicio AND periodo_fin = v_fin
      );

    -- 2. Actualizar el avance del periodo actual con lo que lleva el operador en el día
    UPDATE historial_puntos hp
    JOIN operadores o ON hp.id_operador = o.id
    SET 
        hp.puntaje_periodo = o.puntaje_total,
        -- El acumulado histórico es: el acumulado de periodos anteriores + el puntaje del periodo actual
        hp.puntaje_acumulado = COALESCE((
            SELECT SHARED_HP.puntaje_acumulado
            FROM (SELECT * FROM historial_puntos) SHARED_HP
            WHERE SHARED_HP.id_operador = o.id 
              AND (SHARED_HP.periodo_inicio != v_inicio OR SHARED_HP.periodo_fin != v_fin)
            ORDER BY SHARED_HP.id DESC
            LIMIT 1
        ), 0) + o.puntaje_total
    WHERE hp.periodo_inicio = v_inicio 
      AND hp.periodo_fin = v_fin
      AND o.activo = 1;

END //

DELIMITER ;

-- ev_cierre_y_reset_periodo.sql
DROP EVENT IF EXISTS `ev_cierre_y_reset_periodo`;
DELIMITER //

CREATE EVENT ev_cierre_y_reset_periodo
ON SCHEDULE EVERY 1 MONTH
STARTS '2026-07-30 23:59:59' -- Próxima ejecución (se calcula según tu fecha actual)
DO
BEGIN
    -- Resetear el puntaje total de los operadores a 0.
    -- Así, el día 15 por la mañana el conteo inicia limpio.
    UPDATE operadores
    SET puntaje_total = 0
    WHERE activo = 1;

END //

DELIMITER ;

-- ev_limpieza_semanal_registros.sql
DROP EVENT IF EXISTS `ev_limpieza_semanal_registros`;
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

-- tg_insert.sql
DELIMITER $$
DROP TRIGGER IF EXISTS `tg_insert`$$
CREATE TRIGGER tg_insert
AFTER INSERT ON products
FOR EACH ROW
CALL sp_calcular_puntaje(
    NEW.id,
    NEW.medida_alto_producto,
    NEW.medida_ancho_producto,
    NEW.medida_largo_producto
)
$$
DELIMITER ;

-- tg_update.sql
DELIMITER $$
DROP TRIGGER IF EXISTS `tg_update`$$
CREATE TRIGGER tg_update
AFTER UPDATE ON products
FOR EACH ROW
CALL sp_calcular_puntaje(
    NEW.id,
    NEW.medida_alto_producto,
    NEW.medida_ancho_producto,
    NEW.medida_largo_producto
)
$$
DELIMITER ;
