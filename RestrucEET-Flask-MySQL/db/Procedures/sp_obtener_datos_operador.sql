-- Datos de configuración de un operador (área, sucursal, tipo, impresoras). Genérico.
CREATE PROCEDURE `sp_obtener_datos_operador`(IN p_operador_id INT)
BEGIN
    SELECT id, nombre, apellido, area_asignada, sucursal,
           tipo_empleado, impresora, etiquetadora
    FROM operadores
    WHERE id = p_operador_id;
END