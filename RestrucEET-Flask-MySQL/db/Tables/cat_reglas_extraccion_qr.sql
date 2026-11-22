CREATE TABLE `cat_reglas_extraccion_qr` (
  `id_regla` int NOT NULL AUTO_INCREMENT,
  `nombre_formato` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `regex_detector` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Regex para saber si el QR pertenece a esta regla',
  `tipo_extraccion` enum('RANGO','LISTA','CONTIGUO') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Estrategia para Python',
  `regex_limpieza` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Palabras a borrar (Ej: FROM, TO)',
  `caracter_separador` varchar(10) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Separador resultante o longitud para contiguos',
  `prioridad` int DEFAULT '10' COMMENT 'Orden de evaluación (menor = se evalúa primero)',
  `activo` tinyint(1) DEFAULT '1',
  PRIMARY KEY (`id_regla`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
