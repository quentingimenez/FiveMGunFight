-- =============================================================================
--  gf_core - VOITURE DES MODES (module pur, sans native)
--  Choisit la voiture qu'un mode (redzone, attaque) donne au joueur :
--    1. la voiture équipée au casier (état gf_vehicle, posé par gf_inventory) ;
--    2. le véhicule de base (GlobalState.gf_vehicle_base, gf_vehicles) ;
--    3. le modèle demandé par le mode.
--  Un modèle absent des versions publiées par gf_vehicles (donc non déclaré),
--  ou qui a déjà fait planter ce jeu (estMauvais), est sauté.
--  Testé par tests/lua/vehicule_mode_test.lua.
-- =============================================================================

GFVehiculeMode = {}

local function utilisable(modele, versions, estMauvais)
    return type(modele) == 'string' and type(versions) == 'table' and versions[modele] ~= nil
        and not estMauvais(modele)
end

function GFVehiculeMode.choisir(demande, equipee, base, versions, estMauvais)
    if utilisable(equipee, versions, estMauvais) then return equipee end
    if utilisable(base, versions, estMauvais) then return base end
    return demande
end

--- Custom à appliquer à la voiture créée : celle du joueur (état
--- gf_vehicle_custom, bouton CUSTOM du casier) si c'est sa voiture équipée, ou
--- celle d'origine (véhicule de base) s'il n'en a pas équipé. Sinon nil : gf_vehicles
--- applique sa custom par défaut.
function GFVehiculeMode.custom(modele, equipee, base, customJoueur)
    if type(customJoueur) ~= 'table' then return nil end
    if modele == (equipee or base) then return customJoueur end
    return nil
end
