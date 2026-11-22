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
