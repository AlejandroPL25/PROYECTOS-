CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_insertar_nuevo_producto`(in p_upc varchar(13), p_name_product text, p_sku varchar(32),  p_medida_alto_producto varchar(7), 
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