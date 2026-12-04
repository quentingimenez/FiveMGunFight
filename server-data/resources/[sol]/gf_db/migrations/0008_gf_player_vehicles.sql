-- Garage : véhicules possédés par joueur, gagnés dans la caisse Voitures.
CREATE TABLE IF NOT EXISTS gf_player_vehicles (
    identifier VARCHAR(64) NOT NULL,
    model VARCHAR(32) NOT NULL,
    origin VARCHAR(16) NOT NULL DEFAULT 'admin',
    obtained_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (identifier, model)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
