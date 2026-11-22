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
