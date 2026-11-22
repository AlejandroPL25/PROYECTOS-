CREATE TABLE `operadores` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador único de los operadores',
  `nombre` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Nombre de los operadores',
  `apellido` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Apellido de los operadores',
  `correo` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Correo de los operadores',
  `contrasena` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Hash de la contraseña (werkzeug/scrypt)',
  `activo` tinyint DEFAULT '1' COMMENT 'Si esta activo dicho operador',
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha del registro del operador',
  `area_asignada` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Ambas' COMMENT 'Área: E-commerce, General o Ambas',
  `puntaje_total` decimal(10,2) DEFAULT NULL,
  `tipo_empleado` varchar(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'Operador' COMMENT 'Operador, Chofer, Auxiliar...',
  `sucursal` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Guadalajara' COMMENT 'Sucursal del operador',
  `impresora` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'IP de la impresora de hojas',
  `etiquetadora` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'IP de la etiquetadora Zebra',
  PRIMARY KEY (`id`),
  UNIQUE KEY `correo` (`correo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena a los operadores';
