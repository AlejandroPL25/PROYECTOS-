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