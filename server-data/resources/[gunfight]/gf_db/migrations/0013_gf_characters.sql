-- Personnages du lobby : une ligne par joueur (gf_lobby, ADR 0017).
-- character_data = JSON normalisé par gf_lobby ; NULL = personnage réinitialisé.
-- revision = 0 : ligne venue de characters.json ; 1 et plus : écrite en jeu.
CREATE TABLE IF NOT EXISTS gf_characters (
    identifier VARCHAR(64) NOT NULL,
    character_data TEXT NULL,
    revision INT UNSIGNED NOT NULL DEFAULT 0,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (identifier)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
-- Imports terminés et vérifiés : une ligne par fichier source.
CREATE TABLE IF NOT EXISTS gf_character_imports (
    source VARCHAR(64) NOT NULL,
    entries INT UNSIGNED NOT NULL,
    kept INT UNSIGNED NOT NULL,
    rejected INT UNSIGNED NOT NULL,
    finished_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (source)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
