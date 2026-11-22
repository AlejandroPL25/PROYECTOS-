CREATE TABLE `envios_guias` (
  `id` int NOT NULL AUTO_INCREMENT,
  `orden_surtido` int NOT NULL,
  `guia` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `factura` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Factura asociada a la guía',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_orden_guia` (`orden_surtido`,`guia`),
  CONSTRAINT `envios_guias_ibfk_1` FOREIGN KEY (`orden_surtido`) REFERENCES `orders` (`orden_surtido`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
