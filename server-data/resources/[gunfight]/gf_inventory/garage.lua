-- =============================================================================
--  gf_inventory - GARAGE (serveur)
--  Véhicules possédés par joueur (table gf_player_vehicles), gagnés dans la
--  caisse Voitures (gf_stats). Un véhicule n'est accepté que s'il est déclaré
--  dans gf_vehicles/config.lua : un véhicule ajouté au serveur (script
--  ajouter_vehicule.py) devient gagnable et s'affiche au garage sans autre
--  réglage. Testé par tests/lua/garage_test.lua.
-- =============================================================================

local ORIGINES = { admin = true, crate = true }

local function identifiant(src)
    for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
        if id:find('^license:') then return id end
    end
end

-- Véhicules déclarés par gf_vehicles, indexés par modèle.
local function declares()
    local parModele = {}
    if GetResourceState('gf_vehicles') ~= 'started' then return parModele end
    local ok, liste = pcall(function() return exports.gf_vehicles:GetVehicles() end)
    for _, v in ipairs(ok and type(liste) == 'table' and liste or {}) do
        if type(v) == 'table' and type(v.model) == 'string' then parModele[v.model] = v end
    end
    return parModele
end

--- Ajoute `model` au garage de `cible`. Rend true, 'granted' | 'already', ou
--- false, 'unknown' | 'offline' | 'unavailable'.
local function donner(cible, model, origine)
    origine = ORIGINES[origine] and origine or 'admin'
    if type(model) ~= 'string' or #model < 1 or #model > 32 or not declares()[model] then
        return false, 'unknown'
    end
    if not GetPlayerName(cible) then return false, 'offline' end
    local id = identifiant(cible)
    if not id then return false, 'unavailable' end
    local ajoutes = MySQL.update.await(
        'INSERT IGNORE INTO gf_player_vehicles (identifier, model, origin) VALUES (?, ?, ?)',
        { id, model, origine })
    if ajoutes == nil then return false, 'unavailable' end
    return true, (tonumber(ajoutes) or 0) > 0 and 'granted' or 'already'
end

-- Pas de contrôle admin ici : export serveur appelé par des ressources de
-- confiance (gf_stats pour les caisses).
exports('GiveVehicleToLocker', function(cible, model, origine)
    local ok, resultat, statut = pcall(donner, cible, model, origine)
    if not ok then
        print(('[gf_inventory] garage : %s'):format(tostring(resultat)))
        return false, 'unavailable'
    end
    return resultat, statut
end)

--- Garage d'un joueur : { { model, label, marque?, rarete? }, ... } (véhicules
--- encore déclarés). Partagé avec server.lua (onglet VOITURES du casier).
local function possedes(src)
    local id = identifiant(src)
    if not id then return {} end
    local ok, lignes = pcall(function()
        return MySQL.query.await('SELECT model FROM gf_player_vehicles WHERE identifier = ? ORDER BY obtained_at', { id })
    end)
    local connus = declares()
    local garage = {}
    for _, ligne in ipairs(ok and type(lignes) == 'table' and lignes or {}) do
        local v = connus[ligne.model]
        if v then
            garage[#garage + 1] = { model = v.model, label = v.label or v.model, marque = v.marque, rarete = v.rarete }
        end
    end
    return garage
end

GFGarage = { possedes = possedes }

exports('GetOwnedVehicles', possedes)
