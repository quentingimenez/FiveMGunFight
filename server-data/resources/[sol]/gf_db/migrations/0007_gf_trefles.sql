-- Monnaie du jeu : les trèfles (gagnés en partie, dépensés dans les caisses).
CREATE TABLE IF NOT EXISTS gf_trefles (
    identifier VARCHAR(64) NOT NULL,
    balance BIGINT UNSIGNED NOT NULL DEFAULT 0,
    earned BIGINT UNSIGNED NOT NULL DEFAULT 0,
    spent BIGINT UNSIGNED NOT NULL DEFAULT 0,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (identifier)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
CREATE TABLE IF NOT EXISTS gf_crate_openings (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    identifier VARCHAR(64) NOT NULL,
    crate_id VARCHAR(32) NOT NULL,
    weapon_id VARCHAR(48) NOT NULL,
    price INT UNSIGNED NOT NULL,
    refund INT UNSIGNED NOT NULL DEFAULT 0,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_gf_crate_openings_identifier (identifier)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
