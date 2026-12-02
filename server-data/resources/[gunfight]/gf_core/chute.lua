-- =============================================================================
--  gf_core - CHUTES (client)
--  Pas de dégâts de chute (Config.FallDamage = false, défaut) : multiplicateurs
--  de dégâts de chute à 0 et hauteur de chute mortelle hors d'atteinte. Les
--  natifs sont passés en paramètre (testé par tests/lua/chute_test.lua) ;
--  client.lua l'applique au démarrage et à chaque apparition.
-- =============================================================================

GFChute = {}

local HAUTEUR_JAMAIS_MORTELLE = 100000.0

function GFChute.appliquer(config, natifs)
    if type(config) == 'table' and config.FallDamage == true then return end
    natifs.SetFallDamageMultiplier(0.0)
    natifs.SetFallDamageLandOnFootMultiplier(0.0)
    natifs.SetPlayerKillFallHeight(HAUTEUR_JAMAIS_MORTELLE)
end
