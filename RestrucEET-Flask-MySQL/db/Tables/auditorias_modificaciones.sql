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
