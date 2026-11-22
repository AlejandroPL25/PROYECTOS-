CREATE TABLE `solicitudes_autorizacion` (
  `id` int NOT NULL AUTO_INCREMENT,
  `order_id` int NOT NULL,
  `status_anterior` enum('Pendiente','En curso','Surtido','Surtido Parcial','Enviado','Entregado','Cancelado') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `operador_id` int NOT NULL,
  `status_solicitado` int NOT NULL,
  `motivo` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `fecha_creacion` datetime DEFAULT CURRENT_TIMESTAMP,
  `fecha_autorizacion` datetime DEFAULT NULL,
  `autorizado_por` int DEFAULT NULL,
  `estado` enum('Pendiente','Aprobado','Rechazado') CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT 'Pendiente',
  PRIMARY KEY (`id`),
  KEY `fk_operador_id_solicitudes_sa` (`operador_id`),
  KEY `fk_order_id_solicitudes_sa` (`order_id`),
  CONSTRAINT `fk_operador_id_solicitudes_sa` FOREIGN KEY (`operador_id`) REFERENCES `operadores` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_order_id_solicitudes_sa` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
