-- gf_pass : progression saisonnière du pass de combat (ADR 0014) et
-- récompenses déjà remises. Une ligne par joueur et par saison : un
-- changement de saison (mois civil) crée de nouvelles lignes, les paliers
-- et le premium repartent à zéro sans rien supprimer.

CREATE TABLE IF NOT EXISTS gf_pass_progress (
    identifier VARCHAR(64) NOT NULL,
    season_id VARCHAR(7) NOT NULL,
    xp BIGINT UNSIGNED NOT NULL DEFAULT 0,
    premium TINYINT UNSIGNED NOT NULL DEFAULT 0,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (identifier, season_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS gf_pass_grants (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    identifier VARCHAR(64) NOT NULL,
    season_id VARCHAR(7) NOT NULL,
    level SMALLINT UNSIGNED NOT NULL,
    track VARCHAR(7) NOT NULL,
    reward_id VARCHAR(48) NOT NULL DEFAULT '',
    granted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_pass_grant (identifier, season_id, level, track),
    KEY idx_pass_grants_season (season_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
