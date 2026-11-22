CREATE TABLE `content_historico` (
  `id_historico` int NOT NULL AUTO_INCREMENT,
  `id_auditoria` int NOT NULL,
  `id_order` int NOT NULL,
  `product_sku` varchar(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `description` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
  `amount_original` int NOT NULL,
  PRIMARY KEY (`id_historico`),
  KEY `fk_ch_auditoria` (`id_auditoria`),
  KEY `fk_ch_order` (`id_order`),
  CONSTRAINT `fk_ch_auditoria` FOREIGN KEY (`id_auditoria`) REFERENCES `auditorias_modificaciones` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_ch_order` FOREIGN KEY (`id_order`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
