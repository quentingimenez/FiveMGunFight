-- =============================================================================
--  gf_lobby - ONGLETS DU LOBBY (client)
--  Relaie entre la page du lobby (html/js/hub.js) et les ressources :
--    - Inventaire > Armes : casier de gf_inventory (armes possédées, emplacements),
--      photos de gf_thumbs ;
--    - Leaderboard, Amis : gf_stats (social.lua) ;
--    - Trèfles (solde, multiplicateur) et Caisses : gf_stats (trefles.lua).
--  Messages vers la page : hubLocker, hubLeaderboard, hubFriends, hubSearch,
--  hubEconomy, hubCrates, hubCrateResult, hubError.
-- =============================================================================

local lockerOuvert = false -- la page attend le casier (onglet Armes affiché)
local colorisEnvoyes = false
local photosEnvoyees = {}  -- [nom d'arme] = true : la page les garde, inutile de les renvoyer

-- Familles de coloris du menu Échap (gf_menu/html/data/coloris.json, déclaré
-- dans ses files) : lues ici, car la page ne peut pas les charger elle-même.
local coloris = nil
local function lireColoris()
    if coloris then return coloris end
    local ok, data = pcall(function() return json.decode(LoadResourceFile('gf_menu', 'html/data/coloris.json') or '') end)
    coloris = ok and type(data) == 'table' and data or {}
    return coloris
end

local function repondre(cb, donnees)
    if type(cb) == 'function' then cb(donnees or { ok = true }) end
end

-- Casier : la page le demande, gf_inventory répond par gf_inventory:locker
-- (aussi reçu par gf_menu ; seule la page du lobby en attente le transmet).
RegisterNUICallback('hubLocker', function(_, cb)
    lockerOuvert = true
    TriggerServerEvent('gf_inventory:requestLocker')
    repondre(cb)
end)

RegisterNUICallback('hubLockerClosed', function(_, cb)
    lockerOuvert = false
    repondre(cb)
end)

RegisterNUICallback('hubEquip', function(data, cb)
    if type(data) == 'table' and (data.slot == 1 or data.slot == 2) and type(data.id) == 'string' then
        TriggerServerEvent('gf_inventory:equip', data.slot, data.id)
    end
    repondre(cb)
end)

RegisterNetEvent('gf_inventory:locker', function(data)
    if not lockerOuvert or type(data) ~= 'table' then return end
    CreateThread(function()
        local noms = {}
        for _, weapon in ipairs(type(data.weapons) == 'table' and data.weapons or {}) do
            if type(weapon) == 'table' and type(weapon.name) == 'string' and not photosEnvoyees[weapon.name] then
                noms[#noms + 1] = weapon.name
            end
        end
        local photos = {}
        if #noms > 0 and GetResourceState('gf_thumbs') == 'started' then
            local ok, resultat = pcall(function() return exports.gf_thumbs:Get('weapons', noms) end)
            if ok and type(resultat) == 'table' then
                photos = resultat
                for nom in pairs(resultat) do photosEnvoyees[nom] = true end
            end
        end
        if lockerOuvert then
            local message = { locker = data, photos = photos }
            if not colorisEnvoyes then
                message.coloris = lireColoris()
                colorisEnvoyes = true -- la page garde les familles
            end
            SendNUIMessage({ type = 'hubLocker', data = message })
        end
    end)
end)

-- Classement et amis : gf_stats répond par gf_stats:hub (type, données).
RegisterNUICallback('hubLeaderboard', function(_, cb)
    TriggerServerEvent('gf_stats:leaderboard')
    repondre(cb)
end)

RegisterNUICallback('hubFriends', function(_, cb)
    TriggerServerEvent('gf_stats:friends')
    repondre(cb)
end)

RegisterNUICallback('hubSearch', function(data, cb)
    local texte = type(data) == 'table' and type(data.query) == 'string' and data.query:sub(1, 32) or ''
    TriggerServerEvent('gf_stats:search', texte)
    repondre(cb)
end)

RegisterNUICallback('hubAddFriend', function(data, cb)
    local id = type(data) == 'table' and tonumber(data.id)
    if id then TriggerServerEvent('gf_stats:addFriend', id) end
    repondre(cb)
end)

RegisterNUICallback('hubRemoveFriend', function(data, cb)
    local index = type(data) == 'table' and tonumber(data.index)
    if index then TriggerServerEvent('gf_stats:removeFriend', index) end
    repondre(cb)
end)

-- Trèfles et caisses (gf_stats/trefles.lua).
RegisterNUICallback('hubEconomy', function(_, cb)
    TriggerServerEvent('gf_stats:economy')
    repondre(cb)
end)

RegisterNUICallback('hubCrates', function(_, cb)
    TriggerServerEvent('gf_stats:crates')
    repondre(cb)
end)

RegisterNUICallback('hubOpenCrate', function(data, cb)
    local id = type(data) == 'table' and type(data.id) == 'string' and data.id:sub(1, 32)
    if id then TriggerServerEvent('gf_stats:openCrate', id) end
    repondre(cb)
end)

-- Solde à jour au retour au lobby (les gains arrivent aussi pendant les parties).
RegisterNetEvent('gf_core:modeChanged', function(mode)
    if mode == 'lobby' then TriggerServerEvent('gf_stats:economy') end
end)

-- Photos des armes des caisses (gf_thumbs), ajoutées avant l'envoi à la page.
local function avecPhotos(armes, suite)
    CreateThread(function()
        local noms = {}
        for _, arme in ipairs(armes) do
            if type(arme) == 'table' and type(arme.name) == 'string' then noms[#noms + 1] = arme.name end
        end
        local photos = {}
        if #noms > 0 and GetResourceState('gf_thumbs') == 'started' then
            local ok, resultat = pcall(function() return exports.gf_thumbs:Get('weapons', noms) end)
            if ok and type(resultat) == 'table' then photos = resultat end
        end
        suite(photos)
    end)
end

local TYPES = {
    leaderboard = 'hubLeaderboard', friends = 'hubFriends', search = 'hubSearch', error = 'hubError',
    economy = 'hubEconomy', crateResult = 'hubCrateResult',
}
RegisterNetEvent('gf_stats:hub', function(kind, donnees)
    if kind == 'crates' and type(donnees) == 'table' then
        local armes = {}
        for _, caisse in ipairs(donnees) do
            for _, arme in ipairs(type(caisse) == 'table' and type(caisse.weapons) == 'table' and caisse.weapons or {}) do
                armes[#armes + 1] = arme
            end
        end
        return avecPhotos(armes, function(photos)
            SendNUIMessage({ type = 'hubCrates', data = { crates = donnees, photos = photos } })
        end)
    end
    local cible = TYPES[kind]
    if cible then SendNUIMessage({ type = cible, data = donnees }) end
end)
