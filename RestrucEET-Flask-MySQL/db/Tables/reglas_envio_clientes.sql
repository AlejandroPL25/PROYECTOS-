CREATE TABLE `reglas_envio_clientes` (
  `id` int NOT NULL AUTO_INCREMENT,
  `nombre_cliente` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `tipo_envio` enum('cajas','cajas_pallet','pallet_solo') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'cajas',
  PRIMARY KEY (`id`),
  UNIQUE KEY `nombre_cliente` (`nombre_cliente`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
