-- =============================================================================
--  gf_core - ANTI-ÉCRASEMENT (règle pure, sans natif FiveM)
--  En redzone et en attaque de zone, un véhicule proche qui roule traverse les
--  joueurs à pied : on ne peut écraser personne (les dégâts d'un choc sont
--  calculés par le jeu de la victime, le serveur ne peut pas les annuler).
--  Couper les collisions plus largement rendait les véhicules et leurs
--  occupants intouchables aux balles (docs/pieges-fivem.md § 4).
--  Utilisé par client.lua ; testé par tests/lua/ecrasement_test.lua.
-- =============================================================================

GfEcrasement = {}

GfEcrasement.MODES = { redzone = true, attack = true }
GfEcrasement.DISTANCE = 12.0 -- m : au-delà, aucun choc possible avant la prochaine image
GfEcrasement.VITESSE = 1.5   -- m/s : un véhicule à l'arrêt reste solide (et touchable)

--- Collisions à couper entre un joueur à pied et un véhicule (ou entre son
--- véhicule et un joueur à pied) : mode concerné, véhicule proche et en mouvement.
function GfEcrasement.couper(mode, distance, vitesse)
    return GfEcrasement.MODES[mode] == true
        and (tonumber(distance) or math.huge) < GfEcrasement.DISTANCE
        and (tonumber(vitesse) or 0) > GfEcrasement.VITESSE
end
