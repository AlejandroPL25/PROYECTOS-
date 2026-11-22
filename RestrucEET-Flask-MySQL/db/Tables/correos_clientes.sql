CREATE TABLE `correos_clientes` (
  `id` int NOT NULL AUTO_INCREMENT,
  `palabra_clave` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Puede ser el numero_cliente o la ciudad de la sucursal',
  `correo_destino` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `activo` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
