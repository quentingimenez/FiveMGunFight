--  Boutique v1 : solde de coins par joueur et journal des achats.
--  Calque de 0007_gf_trefles.sql (mêmes colonnes, même moteur, même collation).

CREATE TABLE IF NOT EXISTS `gf_coins` (
    `identifier` VARCHAR(64) NOT NULL,
    `balance` BIGINT UNSIGNED NOT NULL DEFAULT 0,
    `earned` BIGINT UNSIGNED NOT NULL DEFAULT 0,
    `spent` BIGINT UNSIGNED NOT NULL DEFAULT 0,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--  Journal des achats de packs (une ligne par pack livré). Modèle :
--  gf_crate_openings.

CREATE TABLE IF NOT EXISTS gf_shop_purchases (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    identifier VARCHAR(64) NOT NULL,
    pack_id VARCHAR(32) NOT NULL,
    price INT UNSIGNED NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_gf_shop_purchases_identifier (identifier)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
