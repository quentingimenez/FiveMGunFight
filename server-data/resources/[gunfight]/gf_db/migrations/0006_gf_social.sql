-- Victoires en attaque de zone (classement du lobby) et liste d'amis.
ALTER TABLE gf_stats_players
    ADD COLUMN IF NOT EXISTS attack_wins INT UNSIGNED NOT NULL DEFAULT 0 AFTER wins,
    ADD INDEX IF NOT EXISTS idx_attack_wins (attack_wins);
CREATE TABLE IF NOT EXISTS gf_friends (
    identifier VARCHAR(64) NOT NULL,
    friend_identifier VARCHAR(64) NOT NULL,
    friend_name VARCHAR(64) NOT NULL DEFAULT '',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (identifier, friend_identifier),
    KEY idx_gf_friends_friend (friend_identifier)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
