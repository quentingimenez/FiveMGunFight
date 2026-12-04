-- Garage : custom de chaque voiture par joueur (bouton CUSTOM du casier, toit de
-- la Maze Bank). props = JSON nettoyé par gf_vehicles (SanitizeCustom).
CREATE TABLE IF NOT EXISTS gf_player_vehicle_customs (
    identifier VARCHAR(64) NOT NULL,
    model VARCHAR(32) NOT NULL,
    props TEXT NOT NULL,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (identifier, model)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
