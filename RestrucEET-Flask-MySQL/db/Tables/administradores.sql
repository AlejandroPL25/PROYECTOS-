CREATE TABLE `administradores` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Llave primaria | Identificador único de los administradores',
  `nombre` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Nombre de los administradores',
  `apellido` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Correo de los administradores',
  `correo` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Correo de los administradores',
  `contrasena` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Hash de la contraseña (werkzeug/scrypt)',
  `activo` tinyint DEFAULT '1' COMMENT 'Si esta activo dicho administrador',
  `created_at` datetime DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha del registro del administrador',
  `rol` varchar(30) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'General' COMMENT 'Sub-rol: General, Logistica, Ecommerce, SuperAdmin',
  `sucursal` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Sucursal que administra (TODAS = SuperAdmin)',
  PRIMARY KEY (`id`),
  UNIQUE KEY `correo` (`correo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Tabla que almacena a los administradores';
