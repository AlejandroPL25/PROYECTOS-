CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_gestionar_cajas_surtido`(IN p_order_id INT)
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