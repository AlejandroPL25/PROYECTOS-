CREATE TABLE `asistente_consultas` (
  `id` int NOT NULL AUTO_INCREMENT COMMENT 'Identificador de la consulta',
  `tipo_usuario` enum('admin','operador') COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Tipo de cuenta que preguntó',
  `usuario_id` int NOT NULL COMMENT 'Id del administrador u operador',
  `rol` varchar(30) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Rol con el que se respondió (operador, chofer, admin General, Logistica...)',
  `pagina` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Pantalla desde donde se hizo la pregunta',
  `pregunta` text COLLATE utf8mb4_general_ci NOT NULL COMMENT 'Texto de la pregunta',
  `herramientas` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'Consultas a datos que usó el asistente para responder',
  `tokens_entrada` int DEFAULT NULL COMMENT 'Tokens de entrada consumidos',
  `tokens_salida` int DEFAULT NULL COMMENT 'Tokens de salida consumidos',
  `exito` tinyint(1) NOT NULL DEFAULT '1' COMMENT '1 = respondió, 0 = error',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Fecha de la pregunta',
  PRIMARY KEY (`id`),
  KEY `idx_asistente_fecha` (`created_at`),
  KEY `idx_asistente_usuario` (`tipo_usuario`,`usuario_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='Bitácora de preguntas al asistente de ayuda con IA';
