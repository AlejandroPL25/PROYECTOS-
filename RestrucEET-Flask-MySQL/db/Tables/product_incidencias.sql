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
