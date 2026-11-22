CREATE TRIGGER tg_update
AFTER UPDATE ON products
FOR EACH ROW
CALL sp_calcular_puntaje(
    NEW.id,
    NEW.medida_alto_producto,
    NEW.medida_ancho_producto,
    NEW.medida_largo_producto
);