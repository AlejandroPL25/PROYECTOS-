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
