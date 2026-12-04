-- Garage : voiture équipée par joueur pour les modes (redzone, attaque).
-- Sans ligne, le joueur a la voiture d'origine (véhicule de base des modes).
CREATE TABLE IF NOT EXISTS gf_player_vehicle_equipped (
    identifier VARCHAR(64) NOT NULL,
    model VARCHAR(32) NOT NULL,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (identifier)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
