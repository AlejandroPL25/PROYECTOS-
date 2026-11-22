-- =====================================================================
-- Datos de demostración (todos ficticios). Cargar después de esquema.sql y rutinas.sql:
--   mysql --default-character-set=utf8mb4 -u <usuario> -p <base> < db/datos_demo.sql
--
-- Usuarios (contraseña para todos: Demo1234!)
--   admin@demo.local       Administrador general (ve todas las sucursales)
--   logistica@demo.local   Administrador de logística / embarque
--   ecommerce@demo.local   Administrador de e-commerce
--   operador@demo.local    Operador de almacén (pedidos generales y e-commerce)
--   chofer@demo.local      Chofer (entregas locales)
-- =====================================================================
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

INSERT INTO administradores (id, nombre, apellido, correo, contrasena, activo, rol, sucursal) VALUES
  (1, 'Ana', 'Demo', 'admin@demo.local', 'scrypt:32768:8:1$LcGsHmdtPLpxPkZn$a950c40cf693291d70c18f494cc1988cb63d03d69abe6180e122191114bf6c2e11d7a8b9081092b5a86133651542cb59f5c5641e15ba0aa6eb08ce8bac9425c6', 1, 'General', 'TODAS'),
  (2, 'Luis', 'Logística', 'logistica@demo.local', 'scrypt:32768:8:1$LcGsHmdtPLpxPkZn$a950c40cf693291d70c18f494cc1988cb63d03d69abe6180e122191114bf6c2e11d7a8b9081092b5a86133651542cb59f5c5641e15ba0aa6eb08ce8bac9425c6', 1, 'Logistica', 'Guadalajara'),
  (3, 'Sofía', 'Tienda', 'ecommerce@demo.local', 'scrypt:32768:8:1$LcGsHmdtPLpxPkZn$a950c40cf693291d70c18f494cc1988cb63d03d69abe6180e122191114bf6c2e11d7a8b9081092b5a86133651542cb59f5c5641e15ba0aa6eb08ce8bac9425c6', 1, 'Ecommerce', 'Guadalajara');

INSERT INTO operadores (id, nombre, apellido, correo, contrasena, activo, area_asignada, puntaje_total, tipo_empleado, sucursal, impresora, etiquetadora) VALUES
  (1, 'Carlos', 'Operador', 'operador@demo.local', 'scrypt:32768:8:1$LcGsHmdtPLpxPkZn$a950c40cf693291d70c18f494cc1988cb63d03d69abe6180e122191114bf6c2e11d7a8b9081092b5a86133651542cb59f5c5641e15ba0aa6eb08ce8bac9425c6', 1, 'ambas', 0, 'Operador', 'Guadalajara', NULL, NULL),
  (2, 'Diana', 'Empaque', 'empaque@demo.local', 'scrypt:32768:8:1$LcGsHmdtPLpxPkZn$a950c40cf693291d70c18f494cc1988cb63d03d69abe6180e122191114bf6c2e11d7a8b9081092b5a86133651542cb59f5c5641e15ba0aa6eb08ce8bac9425c6', 1, 'e-commerce', 0, 'Operador', 'Guadalajara', NULL, NULL),
  (3, 'Pedro', 'Chofer', 'chofer@demo.local', 'scrypt:32768:8:1$LcGsHmdtPLpxPkZn$a950c40cf693291d70c18f494cc1988cb63d03d69abe6180e122191114bf6c2e11d7a8b9081092b5a86133651542cb59f5c5641e15ba0aa6eb08ce8bac9425c6', 1, 'ambas', 0, 'Chofer', 'Guadalajara', NULL, NULL);

INSERT INTO products (id, upc, name_product, sku, medida_alto_producto, medida_ancho_producto, medida_largo_producto, peso_producto, status) VALUES
  (1, '750100000001', 'Mouse inalámbrico', 'DEMO-MOU-01', '4', '6', '11', 0.12, 'Activo'),
  (2, '750100000002', 'Teclado mecánico', 'DEMO-TEC-01', '4', '14', '44', 0.95, 'Activo'),
  (3, '750100000003', 'Audífonos over-ear', 'DEMO-AUD-01', '20', '18', '9', 0.35, 'Activo'),
  (4, '750100000004', 'Monitor 24 pulgadas', 'DEMO-MON-24', '40', '12', '60', 4.2, 'Activo'),
  (5, '750100000005', 'Silla de escritorio', 'DEMO-SIL-01', '65', '60', '70', 14.5, 'Activo'),
  (6, '750100000006', 'Cable USB-C 1 m', 'DEMO-CAB-01', '2', '10', '12', 0.05, 'Activo');

INSERT INTO catalogo_cajas (id, nombre_caja, largo, ancho, alto, peso_vacia, stock_disponible, tipo_contenedor) VALUES
  (1, 'Caja chica', 30, 20, 15, 0.2, 500, 'Caja'),
  (2, 'Caja mediana', 45, 35, 30, 0.45, 300, 'Caja'),
  (3, 'Caja grande', 70, 60, 60, 0.9, 120, 'Caja'),
  (4, 'Bolsa de envío', 35, 25, 5, 0.03, 800, 'Bolsa');

INSERT INTO catalogo_pallets (id, nombre_pallet, largo, ancho, alto_maximo, peso_vacio, capacidad_peso_kg, stock_disponible) VALUES
  (1, 'Pallet estándar', 120, 100, 150, 20.0, 1000.0, 40);

INSERT INTO orders (id, cliente, numero_cliente, referencia, orden_surtido, warehouse, fecha_pedido, direccion_envio, factura, status, grupo_almacen, tipo_origen) VALUES
  (1, 'Papelería El Ábaco', '1001', 'REF-1001', 90001, 1, (NOW() - INTERVAL 1 DAY), 'Av. Ficticia 123, Col. Centro, Zapopan, Jalisco', 'F-DEMO-0001', 'Pendiente', 'ALMACENES GDL', 'cliente'),
  (2, 'Tecno Oficinas del Bajío', '1002', 'REF-1002', 90002, 1, (NOW() - INTERVAL 1 DAY), 'Calle Demo 45, León, Guanajuato', 'F-DEMO-0002', 'Pendiente', 'ALMACENES GDL', 'cliente'),
  (3, 'Mercado Libre', '2001', 'ML-555001', 90003, 1, (NOW() - INTERVAL 0 DAY), 'Calle Ejemplo 9, Tlaquepaque, Jalisco', 'F-DEMO-0003', 'Pendiente', 'ALMACENES GDL', 'ecommerce'),
  (4, 'Marca A Tienda Online', '2002', 'MA-000777', 90004, 1, (NOW() - INTERVAL 0 DAY), 'Av. Prueba 77, Guadalajara, Jalisco', 'F-DEMO-0004', 'Pendiente', 'ALMACENES GDL', 'ecommerce'),
  (5, 'Comercializadora Norte Demo', '1003', 'REF-1003', 90005, 1, (NOW() - INTERVAL 4 DAY), 'Blvd. Muestra 300, Monterrey, Nuevo León', 'F-DEMO-0005', 'Enviado', 'ALMACENES GDL', 'cliente'),
  (6, 'Distribuidora del Centro', '1004', 'REF-1004', 90006, 1, (NOW() - INTERVAL 6 DAY), 'Calle Modelo 12, Zapopan, Jalisco', 'F-DEMO-0006', 'Entregado', 'ALMACENES GDL', 'cliente'),
  (7, 'Oficinas Capital Demo', '1005', 'REF-1005', 90007, 1, (NOW() - INTERVAL 2 DAY), 'Av. Simulada 500, Coyoacán, Ciudad de México', 'F-DEMO-0007', 'Pendiente', 'ALMACENES MEXICO', 'cliente'),
  (8, 'Escuela Modelo Demo', '1006', 'REF-1006', 90008, 1, (NOW() - INTERVAL 0 DAY), 'Calle Escolar 8, Tonalá, Jalisco', 'F-DEMO-0008', 'Surtiendo', 'ALMACENES GDL', 'cliente');

UPDATE orders SET id_operador = 1, started_at = fecha_pedido + INTERVAL 1 HOUR,
       finished_at = fecha_pedido + INTERVAL 3 HOUR, surtido_at = fecha_pedido + INTERVAL 2 HOUR,
       enviado_at = fecha_pedido + INTERVAL 1 DAY
WHERE id IN (5, 6);
UPDATE orders SET fecha_entrega = fecha_pedido + INTERVAL 2 DAY, recibido_por = 'Recepción Demo' WHERE id = 6;

INSERT INTO master_boxes (id, id_order, description) VALUES
  (1, 1, 'Master box del pedido 90001'),
  (2, 2, 'Master box del pedido 90002'),
  (3, 3, 'Master box del pedido 90003'),
  (4, 4, 'Master box del pedido 90004'),
  (5, 5, 'Master box del pedido 90005'),
  (6, 6, 'Master box del pedido 90006'),
  (7, 7, 'Master box del pedido 90007'),
  (8, 8, 'Master box del pedido 90008');

INSERT INTO content (orden_surtido, id_caja_master, id_order, product_sku, upc, description, amount) VALUES
  (90001, 1, 1, 'DEMO-MOU-01', '750100000001', 'Mouse inalámbrico', 5),
  (90001, 1, 1, 'DEMO-CAB-01', '750100000006', 'Cable USB-C 1 m', 10),
  (90002, 2, 2, 'DEMO-TEC-01', '750100000002', 'Teclado mecánico', 3),
  (90002, 2, 2, 'DEMO-MON-24', '750100000004', 'Monitor 24 pulgadas', 2),
  (90003, 3, 3, 'DEMO-AUD-01', '750100000003', 'Audífonos over-ear', 1),
  (90004, 4, 4, 'DEMO-MOU-01', '750100000001', 'Mouse inalámbrico', 2),
  (90004, 4, 4, 'DEMO-CAB-01', '750100000006', 'Cable USB-C 1 m', 2),
  (90005, 5, 5, 'DEMO-MON-24', '750100000004', 'Monitor 24 pulgadas', 4),
  (90005, 5, 5, 'DEMO-TEC-01', '750100000002', 'Teclado mecánico', 4),
  (90006, 6, 6, 'DEMO-SIL-01', '750100000005', 'Silla de escritorio', 2),
  (90007, 7, 7, 'DEMO-MOU-01', '750100000001', 'Mouse inalámbrico', 8),
  (90007, 7, 7, 'DEMO-TEC-01', '750100000002', 'Teclado mecánico', 8),
  (90007, 7, 7, 'DEMO-AUD-01', '750100000003', 'Audífonos over-ear', 4),
  (90008, 8, 8, 'DEMO-CAB-01', '750100000006', 'Cable USB-C 1 m', 20);

INSERT INTO envios (orden_surtido, paqueteria, operador_id, unidad_transporte, guia, factura, asignado_por) VALUES
  (90005, 'Estafeta', NULL, NULL, 'DEMO0000000001', 'F-DEMO-0005', 2),
  (90006, 'local', 3, 'Camioneta 01', NULL, 'F-DEMO-0006', 2);

INSERT INTO envios_guias (orden_surtido, guia, factura) VALUES
  (90005, 'DEMO0000000001', 'F-DEMO-0005');

INSERT INTO order_incidencias (order_id, tipo, area_responsable, descripcion, id_operador) VALUES
  (5, 'Producto dañado', 'Almacén', 'Una caja del monitor llegó con la esquina golpeada; se reemplazó antes del envío.', 1);

INSERT INTO correos_vendedores (nombre_vendedor, numero_cliente, correo_vendedor, activo) VALUES
  ('Vendedora Demo', '1001', 'ventas@demo.local', 1);

SET FOREIGN_KEY_CHECKS = 1;
