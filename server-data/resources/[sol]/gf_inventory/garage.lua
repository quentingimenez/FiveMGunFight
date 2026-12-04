-- =============================================================================
--  gf_inventory - GARAGE (serveur)
--  Véhicules possédés par joueur (table gf_player_vehicles), gagnés dans la
--  caisse Voitures (gf_stats). Un véhicule n'est accepté que s'il est déclaré
--  dans gf_vehicles/config.lua : un véhicule ajouté au serveur (script
--  ajouter_vehicule.py) devient gagnable et s'affiche au garage sans autre
--  réglage. La voiture d'origine (véhicule de base des modes, le Bison HF) est
--  possédée par tous, sans ligne en base. La voiture équipée (table
--  gf_player_vehicle_equipped) est publiée dans Player(src).state.gf_vehicle :
--  gf_core la fait apparaître dans les modes. La custom de chaque voiture
--  (bouton CUSTOM, table gf_player_vehicle_customs) est nettoyée par gf_vehicles ;
--  celle de la voiture équipée est publiée dans Player(src).state.gf_vehicle_custom.
--  Testé par tests/lua/garage_test.lua.
-- =============================================================================

-- origine : 'admin', 'crate' (caisse de trèfles), 'pass' (récompense du pass de
-- combat) ou 'boutique' (pack payé en coins, gf_stats/boutique.lua).
local ORIGINES = { admin = true, crate = true, pass = true, boutique = true }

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

-- Voiture d'origine : le véhicule de base des modes (gf_vehicles).
local function origine()
    local base = GlobalState.gf_vehicle_base
    return type(base) == 'string' and base ~= '' and base or 'gbbisonhf'
end

local function modelesPossedes(id)
    local ok, lignes = pcall(function()
        return MySQL.query.await('SELECT model FROM gf_player_vehicles WHERE identifier = ? ORDER BY obtained_at', { id })
    end)
    local modeles = {}
    for _, ligne in ipairs(ok and type(lignes) == 'table' and lignes or {}) do
        if type(ligne.model) == 'string' then modeles[#modeles + 1] = ligne.model end
    end
    return modeles
end

local function possede(id, modele)
    if modele == origine() then return true end
    for _, m in ipairs(modelesPossedes(id)) do
        if m == modele then return true end
    end
    return false
end

local equipees = {} -- [src] = modèle équipé (nil : voiture d'origine)

--- Custom enregistrée d'une voiture pour ce joueur, ou nil.
local function lireCustom(id, modele)
    local ok, lignes = pcall(function()
        return MySQL.query.await('SELECT props FROM gf_player_vehicle_customs WHERE identifier = ? AND model = ?',
            { id, modele })
    end)
    local brut = ok and type(lignes) == 'table' and lignes[1] and lignes[1].props
    if brut == nil then return nil end
    local okJson, props = pcall(json.decode, brut)
    return okJson and type(props) == 'table' and props or nil
end

-- Publie la voiture équipée et sa custom (lues par gf_core dans les modes).
local function publier(src, id, modele)
    Player(src).state:set('gf_vehicle', modele, true)
    Player(src).state:set('gf_vehicle_custom', lireCustom(id, modele or origine()), true)
end

--- Garage d'un joueur : voiture d'origine, puis véhicules gagnés ou donnés,
--- encore déclarés : { { model, label, marque?, rarete?, origine?, equipped? } }.
--- Partagé avec server.lua (onglet VOITURES du casier).
local function possedes(src)
    local id = identifiant(src)
    if not id then return {} end
    local connus = declares()
    local garage, vus = {}, {}
    local equipee = equipees[src] or origine()
    local function ajouter(modele, estOrigine)
        local v = connus[modele]
        if not v or vus[modele] then return end
        vus[modele] = true
        garage[#garage + 1] = {
            model = v.model, label = v.label or v.model, marque = v.marque, rarete = v.rarete,
            origine = estOrigine or nil, equipped = modele == equipee or nil,
        }
    end
    ajouter(origine(), true)
    for _, modele in ipairs(modelesPossedes(id)) do ajouter(modele, false) end
    return garage
end

--- Équipe `modele` pour les modes. Rend true, ou false, 'unknown' | 'not_owned'
--- | 'unavailable'.
local function equiper(src, modele)
    if type(modele) ~= 'string' or #modele > 32 or not declares()[modele] then return false, 'unknown' end
    local id = identifiant(src)
    if not id then return false, 'unavailable' end
    if not possede(id, modele) then return false, 'not_owned' end
    local ecrit = MySQL.update.await(
        'INSERT INTO gf_player_vehicle_equipped (identifier, model) VALUES (?, ?) ON DUPLICATE KEY UPDATE model = VALUES(model)',
        { id, modele })
    if ecrit == nil then return false, 'unavailable' end
    equipees[src] = modele
    publier(src, id, modele)
    return true
end

--- Connexion (ou redémarrage de la ressource) : reprend la voiture enregistrée
--- si elle est encore possédée et déclarée, sinon la voiture d'origine.
local function charger(src)
    local id = identifiant(src)
    if not id then return end
    local ok, lignes = pcall(function()
        return MySQL.query.await('SELECT model FROM gf_player_vehicle_equipped WHERE identifier = ?', { id })
    end)
    local modele = ok and type(lignes) == 'table' and lignes[1] and lignes[1].model
    if type(modele) ~= 'string' or not declares()[modele] or not possede(id, modele) then modele = nil end
    equipees[src] = modele
    publier(src, id, modele)
end

--- Custom d'une voiture possédée, pour le menu CUSTOM (nil sans custom).
local function custom(src, modele)
    local id = identifiant(src)
    if not id or type(modele) ~= 'string' then return nil end
    return lireCustom(id, modele)
end

--- Enregistre la custom d'une voiture possédée, nettoyée par gf_vehicles. Rend
--- true, ou false, 'unknown' | 'not_owned' | 'unavailable'.
local function enregistrerCustom(src, modele, props)
    if type(modele) ~= 'string' or #modele > 32 or not declares()[modele] then return false, 'unknown' end
    local id = identifiant(src)
    if not id then return false, 'unavailable' end
    if not possede(id, modele) then return false, 'not_owned' end
    local ok, propre = pcall(function() return exports.gf_vehicles:SanitizeCustom(props) end)
    if not ok or type(propre) ~= 'table' then return false, 'unavailable' end
    local ecrit = MySQL.update.await(
        'INSERT INTO gf_player_vehicle_customs (identifier, model, props) VALUES (?, ?, ?) '
            .. 'ON DUPLICATE KEY UPDATE props = VALUES(props)',
        { id, modele, json.encode(propre) })
    if ecrit == nil then return false, 'unavailable' end
    if modele == (equipees[src] or origine()) then
        Player(src).state:set('gf_vehicle_custom', propre, true)
    end
    return true
end

-- Départ du joueur : la voiture équipée reste en base, seule la copie en mémoire part.
local function oublier(src) equipees[src] = nil end

GFGarage = {
    possedes = possedes, equiper = equiper, charger = charger, oublier = oublier,
    custom = custom, enregistrerCustom = enregistrerCustom,
}

exports('GetOwnedVehicles', possedes)
