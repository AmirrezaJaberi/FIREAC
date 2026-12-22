-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
CREATE TABLE IF NOT EXISTS `waterac_admin` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `identifier` varchar(128) NOT NULL,
  `player_name` varchar(128) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_waterac_admin_identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS `waterac_banlist` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `PLAYER_NAME` varchar(128) DEFAULT NULL,
  `STEAM` varchar(128) NOT NULL DEFAULT '__NONE__',
  `DISCORD` varchar(64) NOT NULL DEFAULT '__NONE__',
  `LICENSE` varchar(128) NOT NULL DEFAULT '__NONE__',
  `LIVE` varchar(128) NOT NULL DEFAULT '__NONE__',
  `XBL` varchar(128) NOT NULL DEFAULT '__NONE__',
  `IP` varchar(64) NOT NULL DEFAULT '__NONE__',
  `TOKENS` longtext NOT NULL,
  `BANID` bigint unsigned NOT NULL,
  `REASON` text NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_waterac_banid` (`BANID`),
  KEY `idx_waterac_license` (`LICENSE`),
  KEY `idx_waterac_discord` (`DISCORD`),
  KEY `idx_waterac_ip` (`IP`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS `waterac_unban` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `identifier` varchar(128) NOT NULL,
  `player_name` varchar(128) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_waterac_unban_identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS `waterac_whitelist` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `identifier` varchar(128) NOT NULL,
  `player_name` varchar(128) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_waterac_whitelist_identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;
