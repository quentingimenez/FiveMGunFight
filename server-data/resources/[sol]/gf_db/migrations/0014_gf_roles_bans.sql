-- Rôles d'administration (helper, moderateur, admin) donnés par le fondateur,
-- et bannissements. Le fondateur n'est pas stocké ici : il vient de l'ACE.
-- Aucune ligne ne donne d'ACE. Les dates sont des secondes Unix (BIGINT).
CREATE TABLE IF NOT EXISTS gf_admin_roles (
    license VARCHAR(64) NOT NULL PRIMARY KEY,
    role VARCHAR(16) NOT NULL,
    nom VARCHAR(64) NOT NULL DEFAULT '',
    attribue_ts BIGINT NOT NULL,
    attribue_par_nom VARCHAR(64) NOT NULL DEFAULT ''
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- Un ban : expire_ts NULL = définitif ; levee_ts renseigné = levé.
-- Les identifiants sont des colonnes indexées (jamais d'adresse IP).
CREATE TABLE IF NOT EXISTS gf_bans (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    cree_ts BIGINT NOT NULL,
    expire_ts BIGINT NULL,
    levee_ts BIGINT NULL,
    raison VARCHAR(120) NOT NULL,
    nom_joueur VARCHAR(64) NOT NULL DEFAULT '',
    auteur_nom VARCHAR(64) NOT NULL,
    auteur_role VARCHAR(16) NOT NULL,
    auteur_license VARCHAR(64) NULL,
    levee_par_nom VARCHAR(64) NULL,
    levee_par_role VARCHAR(16) NULL,
    levee_par_license VARCHAR(64) NULL,
    license VARCHAR(64) NULL,
    license2 VARCHAR(64) NULL,
    fivem VARCHAR(64) NULL,
    discord VARCHAR(64) NULL,
    steam VARCHAR(64) NULL,
    KEY idx_gf_bans_license (license),
    KEY idx_gf_bans_license2 (license2),
    KEY idx_gf_bans_fivem (fivem),
    KEY idx_gf_bans_discord (discord),
    KEY idx_gf_bans_steam (steam)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
