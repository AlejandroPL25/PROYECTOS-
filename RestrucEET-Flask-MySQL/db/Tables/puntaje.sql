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
