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
