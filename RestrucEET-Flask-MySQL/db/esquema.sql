-- =====================================================================
-- Esquema completo de la base de datos (tablas).
--   mysql --default-character-set=utf8mb4 -u <usuario> -p <base> < db/esquema.sql
-- Después cargar db/rutinas.sql (procedimientos, triggers y eventos).
-- =====================================================================

SET NAMES utf8mb4;
-- Todas las tablas y los parámetros de las rutinas usan utf8mb4_general_ci.
-- MySQL 8 usa utf8mb4_0900_ai_ci por defecto; sin esto, las comparaciones entre
-- parámetros y columnas fallan con 'Illegal mix of collations'.
ALTER DATABASE CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;

SET FOREIGN_KEY_CHECKS = 0;

CREATE TABLE `administradores` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador único de los administradores',
  `nombre` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Nombre de los administradores',
  `apellido` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Correo de los administradores',
  `correo` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Correo de los administradores',
  `contrasena` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Hash de la contraseña (werkzeug/scrypt)',
  `activo` tinyint DEFAULT '1' COMMENT 'Si esta activo dicho administrador',
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha del registro del administrador',
  `rol` varchar(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'General' COMMENT 'Sub-rol: General, Logistica, Ecommerce, SuperAdmin',
  `sucursal` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Sucursal que administra (TODAS = SuperAdmin)',
  PRIMARY KEY (`id`),
  UNIQUE KEY `correo` (`correo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena a los administradores';

CREATE TABLE `api_tokens` (
  `id` int NOT NULL AUTO_INCREMENT,
  `user_type` enum('admin','operador') COLLATE utf8mb4_general_ci NOT NULL,
  `user_id` int NOT NULL,
  `access_token` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `refresh_token` varchar(500) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `expires_at` datetime NOT NULL,
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `user_type` (`user_type`,`user_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `asistente_consultas` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Identificador de la consulta',
  `tipo_usuario` enum('admin','operador') COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Tipo de cuenta que preguntó',
  `usuario_id` int NOT NULL COMMENT 'Id del administrador u operador',
  `rol` varchar(30) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Rol con el que se respondió (operador, chofer, admin General, Logistica...)',
  `pagina` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Pantalla desde donde se hizo la pregunta',
  `pregunta` text COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Texto de la pregunta',
  `herramientas` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Consultas a datos que usó el asistente para responder',
  `tokens_entrada` int DEFAULT NULL COMMENT 'Tokens de entrada consumidos',
  `tokens_salida` int DEFAULT NULL COMMENT 'Tokens de salida consumidos',
  `exito` tinyint(1) NOT NULL DEFAULT '1' COMMENT '1 = respondió, 0 = error',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha de la pregunta',
  PRIMARY KEY (`id`),
  KEY `idx_asistente_fecha` (`created_at`),
  KEY `idx_asistente_usuario` (`tipo_usuario`,`usuario_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Bitácora de preguntas al asistente de ayuda con IA';

CREATE TABLE `auditorias_modificaciones` (
  `id` int NOT NULL AUTO_INCREMENT,
  `order_id` int NOT NULL,
  `id_admin` int NOT NULL,
  `motivo` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Modificación en Auditoría',
  `fecha_modificacion` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_auditoria_order` (`order_id`),
  KEY `fk_auditoria_admin` (`id_admin`),
  CONSTRAINT `fk_auditoria_admin` FOREIGN KEY (`id_admin`) REFERENCES `administradores` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_auditoria_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `autorizaciones_resurtido` (
  `id` int NOT NULL AUTO_INCREMENT,
  `order_id` int NOT NULL,
  `autorizado` enum('no_autorizado','autorizado','pendiente') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'pendiente',
  `autorizado_por` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `comentario` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci,
  `fecha_autorizacion` datetime DEFAULT CURRENT_TIMESTAMP,
  `tipo_permiso` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'resurtido',
  PRIMARY KEY (`id`),
  UNIQUE KEY `order_id` (`order_id`),
  CONSTRAINT `autorizaciones_resurtido_ibfk_1` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `cat_reglas_extraccion_qr` (
  `id_regla` int NOT NULL AUTO_INCREMENT,
  `nombre_formato` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `regex_detector` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Regex para saber si el QR pertenece a esta regla',
  `tipo_extraccion` enum('RANGO','LISTA','CONTIGUO') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Estrategia para Python',
  `regex_limpieza` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Palabras a borrar (Ej: FROM, TO)',
  `caracter_separador` varchar(10) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Separador resultante o longitud para contiguos',
  `prioridad` int DEFAULT '10' COMMENT 'Orden de evaluación (menor = se evalúa primero)',
  `activo` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`id_regla`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `catalogo_cajas` (
  `id` int NOT NULL AUTO_INCREMENT,
  `nombre_caja` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `largo` float DEFAULT NULL,
  `ancho` float DEFAULT NULL,
  `alto` float DEFAULT NULL,
  `peso_vacia` decimal(10,2) DEFAULT NULL,
  `stock_disponible` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `tipo_contenedor` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Caja' COMMENT 'Caja, Bolsa, Sobre...',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `catalogo_pallets` (
  `id` int NOT NULL AUTO_INCREMENT,
  `nombre_pallet` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `largo` float DEFAULT NULL,
  `ancho` float DEFAULT NULL,
  `alto_maximo` float DEFAULT NULL,
  `peso_vacio` decimal(10,2) DEFAULT NULL,
  `capacidad_peso_kg` decimal(10,2) DEFAULT NULL,
  `stock_disponible` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `comentarios` (
  `id` int NOT NULL AUTO_INCREMENT,
  `order_id` int NOT NULL,
  `contenido` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `id_admin` int DEFAULT NULL,
  `id_operador` int DEFAULT NULL,
  `fecha` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `fk_order_id_com` (`order_id`),
  KEY `fk_id_admin_com` (`id_admin`),
  KEY `fk_id_operador_com` (`id_operador`),
  CONSTRAINT `fk_id_admin_com` FOREIGN KEY (`id_admin`) REFERENCES `administradores` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_id_operador_com` FOREIGN KEY (`id_operador`) REFERENCES `operadores` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_order_id_com` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `content` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador único de la orden',
  `orden_surtido` int NOT NULL COMMENT 'El número de surtido que tiene el pedido',
  `id_caja_master` int NOT NULL COMMENT 'Llave primaria de la caja maestra | Identificador único de la caja maestra',
  `id_order` int NOT NULL COMMENT 'Llave primaria de la orden | Identificador único de la orden',
  `product_sku` varchar(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Modelo del producto',
  `upc` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'El código de barras del producto',
  `description` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'La descripcción del producto',
  `amount` int NOT NULL COMMENT 'La cantidad del producto',
  `id_pedido_caja` int DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `fk_product_sku_c` (`product_sku`),
  KEY `fk_id_caja_master_c` (`id_caja_master`),
  KEY `fk_id_order_c` (`id_order`),
  KEY `fk_orden_surtido_c` (`orden_surtido`),
  KEY `fk_upc_c` (`upc`),
  KEY `fk_content_pedido_caja` (`id_pedido_caja`),
  CONSTRAINT `fk_content_pedido_caja` FOREIGN KEY (`id_pedido_caja`) REFERENCES `pedido_cajas_surtido` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_id_caja_master_c` FOREIGN KEY (`id_caja_master`) REFERENCES `master_boxes` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_id_order_c` FOREIGN KEY (`id_order`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_orden_surtido_c` FOREIGN KEY (`orden_surtido`) REFERENCES `orders` (`orden_surtido`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_product_sku_c` FOREIGN KEY (`product_sku`) REFERENCES `products` (`sku`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_upc_c` FOREIGN KEY (`upc`) REFERENCES `products` (`upc`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena el contenido de los pedidos';

CREATE TABLE `content_historico` (
  `id_historico` int NOT NULL AUTO_INCREMENT,
  `id_auditoria` int NOT NULL,
  `id_order` int NOT NULL,
  `product_sku` varchar(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `description` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `amount_original` int NOT NULL,
  PRIMARY KEY (`id_historico`),
  KEY `fk_ch_auditoria` (`id_auditoria`),
  KEY `fk_ch_order` (`id_order`),
  CONSTRAINT `fk_ch_auditoria` FOREIGN KEY (`id_auditoria`) REFERENCES `auditorias_modificaciones` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_ch_order` FOREIGN KEY (`id_order`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `correos_clientes` (
  `id` int NOT NULL AUTO_INCREMENT,
  `palabra_clave` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Puede ser el numero_cliente o la ciudad de la sucursal',
  `correo_destino` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `activo` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `correos_vendedores` (
  `id` int NOT NULL AUTO_INCREMENT,
  `nombre_vendedor` varchar(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `numero_cliente` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Debe coincidir con orders.numero_cliente',
  `correo_vendedor` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `activo` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`id`),
  KEY `idx_numero_cliente` (`numero_cliente`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `envios` (
  `id` int NOT NULL AUTO_INCREMENT,
  `orden_surtido` int NOT NULL,
  `paqueteria` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `operador_id` int DEFAULT NULL,
  `unidad_transporte` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `auxiliar1_id` int DEFAULT NULL,
  `auxiliar2_id` int DEFAULT NULL,
  `auxiliar3_id` int DEFAULT NULL,
  `guia` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `factura` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `asignado_por` int DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `fk_e_operdaor_id` (`operador_id`),
  KEY `fk_e_auxiliar1` (`auxiliar1_id`),
  KEY `fk_e_auxiliar2` (`auxiliar2_id`),
  KEY `fk_e_auxiliar3` (`auxiliar3_id`),
  KEY `fk_e_factura` (`factura`),
  KEY `fk_e_orden_surtido` (`orden_surtido`),
  KEY `fk_envios_admin` (`asignado_por`),
  CONSTRAINT `fk_e_auxiliar1` FOREIGN KEY (`auxiliar1_id`) REFERENCES `operadores` (`id`),
  CONSTRAINT `fk_e_auxiliar2` FOREIGN KEY (`auxiliar2_id`) REFERENCES `operadores` (`id`),
  CONSTRAINT `fk_e_auxiliar3` FOREIGN KEY (`auxiliar3_id`) REFERENCES `operadores` (`id`),
  CONSTRAINT `fk_e_factura` FOREIGN KEY (`factura`) REFERENCES `orders` (`factura`),
  CONSTRAINT `fk_e_operdaor_id` FOREIGN KEY (`operador_id`) REFERENCES `operadores` (`id`),
  CONSTRAINT `fk_e_orden_surtido` FOREIGN KEY (`orden_surtido`) REFERENCES `orders` (`orden_surtido`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_envios_admin` FOREIGN KEY (`asignado_por`) REFERENCES `administradores` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `envios_guias` (
  `id` int NOT NULL AUTO_INCREMENT,
  `orden_surtido` int NOT NULL,
  `guia` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `factura` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Factura asociada a la guía',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_orden_guia` (`orden_surtido`,`guia`),
  CONSTRAINT `envios_guias_ibfk_1` FOREIGN KEY (`orden_surtido`) REFERENCES `orders` (`orden_surtido`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `envios_incidencias` (
  `order_id` int NOT NULL,
  `descripcion` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci,
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP,
  `ruta_archivo` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  PRIMARY KEY (`order_id`),
  CONSTRAINT `envios_incidencias_ibfk_1` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `evidencias_pedido` (
  `id` int NOT NULL AUTO_INCREMENT,
  `order_id` int NOT NULL,
  `ruta_archivo` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `tipo` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `fecha` datetime DEFAULT CURRENT_TIMESTAMP,
  `id_operador` int NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena las fotos de los pedidos';

CREATE TABLE `historial_puntos` (
  `id` int NOT NULL AUTO_INCREMENT,
  `id_operador` int NOT NULL,
  `nombre_operador` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `periodo_inicio` date NOT NULL,
  `periodo_fin` date NOT NULL,
  `puntaje_periodo` decimal(10,2) DEFAULT '0.00',
  `puntaje_acumulado` decimal(10,2) DEFAULT '0.00',
  `fecha_registro` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `id_operador` (`id_operador`),
  CONSTRAINT `historial_puntos_ibfk_1` FOREIGN KEY (`id_operador`) REFERENCES `operadores` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `master_boxes` (
  `id` int NOT NULL AUTO_INCREMENT,
  `id_order` int NOT NULL,
  `id_catalogo_caja` int DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `description` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`),
  KEY `fk_catalogo_caja` (`id_catalogo_caja`),
  KEY `fk_mb_order` (`id_order`),
  CONSTRAINT `fk_catalogo_caja` FOREIGN KEY (`id_catalogo_caja`) REFERENCES `catalogo_cajas` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_mb_order` FOREIGN KEY (`id_order`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `operadores` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador único de los operadores',
  `nombre` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Nombre de los operadores',
  `apellido` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Apellido de los operadores',
  `correo` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Correo de los operadores',
  `contrasena` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Hash de la contraseña (werkzeug/scrypt)',
  `activo` tinyint DEFAULT '1' COMMENT 'Si esta activo dicho operador',
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha del registro del operador',
  `area_asignada` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Ambas' COMMENT 'Área: E-commerce, General o Ambas',
  `puntaje_total` decimal(10,2) DEFAULT NULL,
  `tipo_empleado` varchar(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'Operador' COMMENT 'Operador, Chofer, Auxiliar...',
  `sucursal` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Guadalajara' COMMENT 'Sucursal del operador',
  `impresora` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'IP de la impresora de hojas',
  `etiquetadora` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'IP de la etiquetadora Zebra',
  PRIMARY KEY (`id`),
  UNIQUE KEY `correo` (`correo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena a los operadores';

CREATE TABLE `ordenes_excel` (
  `id` int NOT NULL AUTO_INCREMENT,
  `archivo` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `status` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'pending',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena los archivos de los productos';

CREATE TABLE `order_incidencias` (
  `id` int NOT NULL AUTO_INCREMENT,
  `order_id` int NOT NULL,
  `tipo` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `area_responsable` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `descripcion` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP,
  `id_operador` int DEFAULT NULL COMMENT 'Operador que reportó la incidencia',
  PRIMARY KEY (`id`),
  KEY `fk_order_incidencias` (`order_id`),
  CONSTRAINT `fk_order_incidencias` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Incidencias asociadas a pedidos surtidos parcialmente o cancelados';

CREATE TABLE `orders` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador único de la orden',
  `cliente` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'El nombre del cliente',
  `numero_cliente` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `referencia` varchar(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Es la referencia del pedido',
  `orden_surtido` int NOT NULL COMMENT 'El número de surtido que tiene el pedido',
  `warehouse` int NOT NULL COMMENT 'En qué almacen esta guardado el producto',
  `fecha_pedido` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha de cuando se hizo el pedido',
  `fecha_entrega` datetime DEFAULT NULL COMMENT 'Fecha estimada de la entrega del pedido',
  `direccion_envio` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'La dirección donde se va a entregar el pedido',
  `factura` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'S/F',
  `id_operador` int DEFAULT NULL COMMENT 'Llave primaria | Identificador único de los operadores',
  `status` enum('Surtiendo','Pendiente','En curso','Surtido','Surtido Parcial','Empacado','Enviado','En camino','Entregado','Cancelado') COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'Pendiente' COMMENT 'Estado del pedido',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha en la que se creo la orden',
  `finished_at` datetime DEFAULT NULL COMMENT 'Fecha en la que se cierra el pedido',
  `enviado_at` datetime DEFAULT NULL,
  `started_at` datetime DEFAULT NULL COMMENT 'Fecha en la que se inició el surtido',
  `auditado` tinyint(1) DEFAULT '0',
  `auditor_nombre` varchar(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'No registrado',
  `recibido_por` varchar(150) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `grupo_almacen` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Grupo de almacén de origen (define la sucursal)',
  `tipo_origen` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'cliente' COMMENT 'cliente | ecommerce',
  `surtido_at` datetime DEFAULT NULL COMMENT 'Fecha en la que terminó el surtido',
  `tiempo_pausado_segundos` int NOT NULL DEFAULT '0' COMMENT 'Segundos acumulados en pausa',
  PRIMARY KEY (`id`),
  UNIQUE KEY `orden_surtido` (`orden_surtido`),
  KEY `fk_operador_id_o` (`id_operador`),
  KEY `idx_orders_factura` (`factura`),
  KEY `idx_orders_grupo_almacen` (`grupo_almacen`),
  CONSTRAINT `fk_operador_id_o` FOREIGN KEY (`id_operador`) REFERENCES `operadores` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena los pedidos';

CREATE TABLE `pedido_cajas_surtido` (
  `id` int NOT NULL AUTO_INCREMENT,
  `id_order` int NOT NULL,
  `orden_surtido` int NOT NULL,
  `id_caja_master` int NOT NULL,
  `es_pallet` tinyint(1) DEFAULT '0',
  `parent_bulto_id` int DEFAULT NULL,
  `numero_caja` int NOT NULL,
  `total_esperado` int NOT NULL,
  `escaneados` int DEFAULT '0',
  `estado` enum('ABIERTA','CERRADA','VALIDADA') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'ABIERTA',
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP,
  `closed_at` datetime DEFAULT NULL,
  `modo_libre` tinyint(1) DEFAULT '0',
  `id_catalogo_caja` int DEFAULT NULL COMMENT 'Caja/pallet sugerido por el cubicaje',
  `id_catalogo_seleccionado` int DEFAULT NULL COMMENT 'Caja/pallet que eligió el operador',
  `peso_esperado` float DEFAULT NULL COMMENT 'Peso esperado (kg)',
  `guia_asignada` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Guía de paquetería vinculada',
  PRIMARY KEY (`id`),
  KEY `fk_pcs_order` (`id_order`),
  KEY `fk_pcs_orden` (`orden_surtido`),
  KEY `fk_pcs_master_box` (`id_caja_master`),
  CONSTRAINT `fk_pcs_master_box` FOREIGN KEY (`id_caja_master`) REFERENCES `master_boxes` (`id`),
  CONSTRAINT `fk_pcs_orden` FOREIGN KEY (`orden_surtido`) REFERENCES `orders` (`orden_surtido`),
  CONSTRAINT `fk_pcs_order` FOREIGN KEY (`id_order`) REFERENCES `orders` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `product_incidencias` (
  `id` int NOT NULL AUTO_INCREMENT,
  `tipo` enum('Faltante','Dañado','Producto incorrecto','Error de inventario','Cancelación cliente','Otro') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Estados de las incidencias del producto',
  `descripcion` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `orden_surtido` int NOT NULL COMMENT 'El número de surtido que tiene el pedido',
  `series_code` varchar(13) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Numero de serie del producto',
  `sku` varchar(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Modelo del producto',
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP,
  `order_id` int NOT NULL COMMENT 'El ID de la orden',
  PRIMARY KEY (`id`),
  KEY `fk_orden_surtido_incidencias_pi` (`orden_surtido`),
  KEY `fk_sku_incidencias_pi` (`sku`),
  KEY `fk_order_id_pi` (`order_id`),
  CONSTRAINT `fk_orden_surtido_incidencias_pi` FOREIGN KEY (`orden_surtido`) REFERENCES `orders` (`orden_surtido`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_order_id_pi` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_sku_incidencias_pi` FOREIGN KEY (`sku`) REFERENCES `products` (`sku`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Incidencias asociadas a los registros de los productos surtidos parcialmente o cancelados';

CREATE TABLE `products` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador único del producto',
  `upc` varchar(13) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Código de barras del producto',
  `name_product` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Nombre del producto',
  `sku` varchar(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Modelo del producto',
  `medida_alto_producto` varchar(7) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Medida de la altura del producto en cm',
  `medida_ancho_producto` varchar(7) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Medida del ancho del producto en cm',
  `medida_largo_producto` varchar(7) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Medida del largo del producto en cm',
  `peso_producto` decimal(10,2) NOT NULL COMMENT 'Peso exacto del producto en kg',
  `status` enum('Activo','Inactivo') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'Activo' COMMENT 'El estado en el que se encuentra el producto',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha de creación del producto',
  `update_at` datetime DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP COMMENT 'Fecha de actualización del producto',
  PRIMARY KEY (`id`),
  UNIQUE KEY `upc` (`upc`),
  UNIQUE KEY `sku` (`sku`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena los productos';

CREATE TABLE `puntaje` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador único del registro de puntaje',
  `id_product` int NOT NULL COMMENT 'Id del producto',
  `puntaje_val` int NOT NULL COMMENT 'Puntaje del producto como resultado de su volumen (cm^3)',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha de creación del producto',
  `update_at` datetime DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP COMMENT 'Fecha de actualización del producto',
  PRIMARY KEY (`id`),
  KEY `id_product` (`id_product`),
  CONSTRAINT `puntaje_ibfk_1` FOREIGN KEY (`id_product`) REFERENCES `products` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena puntaje de los productos';

CREATE TABLE `registration` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador unico de registro',
  `order_id` int NOT NULL COMMENT 'Identificador de la orden',
  `upc` varchar(13) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Codigo de barras del producto',
  `series_code` varchar(14) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `status` enum('Surtido','No surtido') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Estado del registro',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha de creación del registro',
  `update_at` datetime DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP COMMENT 'Fecha de actualización del registro',
  `id_pedido_caja` int DEFAULT NULL COMMENT 'Caja/pallet donde quedó la serie',
  PRIMARY KEY (`id`),
  UNIQUE KEY `series_code` (`series_code`),
  KEY `fk_order_id_r` (`order_id`),
  KEY `fk_upc_r` (`upc`),
  KEY `idx_registration_caja` (`id_pedido_caja`),
  CONSTRAINT `fk_order_id_r` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_upc_r` FOREIGN KEY (`upc`) REFERENCES `products` (`upc`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena los registros de las ordenes';

CREATE TABLE `registration_historico` (
  `id_historico` int NOT NULL AUTO_INCREMENT,
  `id_original` int DEFAULT NULL,
  `order_id` int NOT NULL,
  `id_pedido_caja` int NOT NULL,
  `id_lote_borrado` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `upc` varchar(13) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `series_code` varchar(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `status` enum('Surtido','No surtido') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL,
  `created_at` datetime DEFAULT NULL,
  `fecha_eliminacion` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_historico`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `reglas_envio_clientes` (
  `id` int NOT NULL AUTO_INCREMENT,
  `nombre_cliente` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `tipo_envio` enum('cajas','cajas_pallet','pallet_solo') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'cajas',
  PRIMARY KEY (`id`),
  UNIQUE KEY `nombre_cliente` (`nombre_cliente`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `solicitudes_autorizacion` (
  `id` int NOT NULL AUTO_INCREMENT,
  `order_id` int NOT NULL,
  `status_anterior` enum('Pendiente','En curso','Surtido','Surtido Parcial','Enviado','Entregado','Cancelado') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `operador_id` int NOT NULL,
  `status_solicitado` int NOT NULL,
  `motivo` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `fecha_creacion` datetime DEFAULT CURRENT_TIMESTAMP,
  `fecha_autorizacion` datetime DEFAULT NULL,
  `autorizado_por` int DEFAULT NULL,
  `estado` enum('Pendiente','Aprobado','Rechazado') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Pendiente',
  PRIMARY KEY (`id`),
  KEY `fk_operador_id_solicitudes_sa` (`operador_id`),
  KEY `fk_order_id_solicitudes_sa` (`order_id`),
  CONSTRAINT `fk_operador_id_solicitudes_sa` FOREIGN KEY (`operador_id`) REFERENCES `operadores` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_order_id_solicitudes_sa` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

SET FOREIGN_KEY_CHECKS = 1;
