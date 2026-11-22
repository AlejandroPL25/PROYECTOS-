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
