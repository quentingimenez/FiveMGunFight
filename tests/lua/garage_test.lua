-- =============================================================================
--  Test de gf_inventory/garage.lua : véhicules possédés par joueur (gagnés en
--  caisse ou donnés par un admin), voiture d'origine (véhicule de base des
--  modes, possédée par tous) et voiture équipée pour les modes.
--  Lancement : lua5.4 tests/lua/garage_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local exportes = {}
local lignes = {}    -- [identifier .. '|' .. model] = origin
local equipees = {}  -- [identifier] = model
local etats = {}     -- [src] = valeur de Player(src).state.gf_vehicle
local customsEtat = {} -- [src] = valeur de Player(src).state.gf_vehicle_custom
local customs = {}   -- [identifier .. '|' .. model] = props (JSON simulé)
local declares = {
    { model = 'base', label = 'Base' },
    { model = 'gt', label = 'GT', caisse = true, marque = 'Ford', rarete = 'epique' },
    { model = 'autre', label = 'Autre', caisse = true },
}

local env = setmetatable({
    exports = setmetatable({
        gf_vehicles = {
            GetVehicles = function() return declares end,
            -- Nettoyage de gf_vehicles : ne garde que les champs connus.
            SanitizeCustom = function(_, p)
                if type(p) ~= 'table' then return nil end
                return { primary = p.primary, mods = p.mods or {} }
            end,
        },
    }, { __call = function(_, nom, fn) exportes[nom] = fn end }),
    GlobalState = { gf_vehicle_base = 'base' },
    Player = function(src)
        return { state = { set = function(_, cle, valeur, replique)
            assert(replique == true, 'état répliqué')
            if cle == 'gf_vehicle' then etats[src] = valeur
            elseif cle == 'gf_vehicle_custom' then customsEtat[src] = valeur
            else error('état inattendu ' .. tostring(cle)) end
        end } }
    end,
    GetResourceState = function() return 'started' end,
    GetPlayerName = function(src) return src == 1 and 'Joueur' or nil end,
    GetPlayerIdentifiers = function(src) return src == 1 and { 'license:abc' } or {} end,
    json = {
        encode = function(v) return v end,
        decode = function(v) return v end,
    },
    MySQL = {
        update = { await = function(requete, params)
            if requete:find('gf_player_vehicle_customs', 1, true) then
                customs[params[1] .. '|' .. params[2]] = params[3]
                return 1
            end
            if requete:find('gf_player_vehicle_equipped', 1, true) then
                equipees[params[1]] = params[2]
                return 1
            end
            local cle = params[1] .. '|' .. params[2]
            if lignes[cle] then return 0 end
            lignes[cle] = params[3]
            return 1
        end },
        query = { await = function(requete, params)
            if requete:find('gf_player_vehicle_customs', 1, true) then
                local p = customs[params[1] .. '|' .. params[2]]
                return p and { { props = p } } or {}
            end
            if requete:find('gf_player_vehicle_equipped', 1, true) then
                local m = equipees[params[1]]
                return m and { { model = m } } or {}
            end
            local liste = {}
            for cle in pairs(lignes) do
                local id, model = cle:match('^(.-)|(.*)$')
                if id == params[1] then liste[#liste + 1] = { model = model } end
            end
            table.sort(liste, function(a, b) return a.model < b.model end)
            return liste
        end },
    },
}, { __index = _G })

assert(loadfile(root .. '/server-data/resources/[gunfight]/gf_inventory/garage.lua', 't', env))()
local donner = assert(exportes.GiveVehicleToLocker, 'export GiveVehicleToLocker absent')
local garage = assert(exportes.GetOwnedVehicles, 'export GetOwnedVehicles absent')
local G = assert(env.GFGarage, 'GFGarage partagé avec server.lua')

local function verifier(c, m) assert(c, m) end

-- Voiture d'origine : le véhicule de base, possédé par tous, sans ligne en base.
local liste = garage(1)
verifier(#liste == 1 and liste[1].model == 'base' and liste[1].origine == true,
    'voiture d\'origine (Bison HF) dans le garage de tout joueur')
verifier(liste[1].equipped == true, 'voiture d\'origine équipée par défaut')

local ok, statut = donner(1, 'gt', 'crate')
verifier(ok == true and statut == 'granted', 'véhicule gagné : granted')
verifier(lignes['license:abc|gt'] == 'crate', 'enregistré avec son origine')
ok, statut = donner(1, 'gt', 'crate')
verifier(ok == true and statut == 'already', 'déjà possédé : already')
ok, statut = donner(1, 'inconnu', 'crate')
verifier(ok == false and statut == 'unknown', 'véhicule non déclaré refusé')
ok, statut = donner(2, 'gt', 'crate')
verifier(ok == false and statut == 'offline', 'joueur absent refusé')

liste = garage(1)
verifier(#liste == 2 and liste[1].model == 'base' and liste[2].model == 'gt' and liste[2].label == 'GT',
    'garage : origine puis véhicules possédés avec leur nom')
verifier(liste[2].marque == 'Ford' and liste[2].rarete == 'epique', 'garage : marque et rareté pour le casier')
verifier(#garage(2) == 0, 'garage vide pour un joueur sans identifiant')

-- Équiper : seulement une voiture possédée (ou celle d'origine).
ok, statut = G.equiper(1, 'autre')
verifier(ok == false and statut == 'not_owned' and etats[1] == nil, 'voiture non possédée refusée')
ok, statut = G.equiper(1, 'inconnu')
verifier(ok == false and statut == 'unknown', 'voiture non déclarée refusée')
ok = G.equiper(1, 'gt')
verifier(ok == true and etats[1] == 'gt' and equipees['license:abc'] == 'gt', 'voiture équipée : état et base')
liste = garage(1)
verifier(liste[2].equipped == true and not liste[1].equipped, 'garage : la voiture équipée est marquée')
ok = G.equiper(1, 'base')
verifier(ok == true and etats[1] == 'base', 'retour à la voiture d\'origine')

-- Connexion : l'état reprend la voiture enregistrée, si elle est encore possédée.
etats[1] = nil
equipees['license:abc'] = 'gt'
G.charger(1)
verifier(etats[1] == 'gt', 'voiture équipée rechargée à la connexion')
equipees['license:abc'] = 'autre'
G.charger(1)
verifier(etats[1] == nil, 'voiture plus possédée : retour au véhicule de base')

-- Custom par joueur et par voiture (bouton CUSTOM, toit de la Maze Bank).
ok, statut = G.enregistrerCustom(1, 'autre', { primary = { r = 1, g = 2, b = 3 } })
verifier(ok == false and statut == 'not_owned', 'custom d’une voiture non possédée refusée')
ok = G.enregistrerCustom(1, 'gt', { primary = { r = 9, g = 9, b = 9 }, pirate = true })
verifier(ok == true, 'custom enregistrée')
local enregistree = customs['license:abc|gt']
verifier(enregistree and enregistree.primary.r == 9 and enregistree.pirate == nil,
    'custom nettoyée par gf_vehicles avant la base')
verifier(G.custom(1, 'gt').primary.r == 9, 'custom relue')
verifier(G.custom(1, 'autre') == nil, 'pas de custom : nil')
ok = G.enregistrerCustom(1, 'base', { primary = { r = 5, g = 5, b = 5 } })
verifier(ok == true and customsEtat[1] and customsEtat[1].primary.r == 5,
    'custom de la voiture équipée publiée tout de suite (gf_vehicle_custom)')
G.equiper(1, 'gt')
verifier(customsEtat[1] and customsEtat[1].primary.r == 9, 'équiper publie la custom de cette voiture')
G.charger(1)
verifier(etats[1] == 'gt' and customsEtat[1].primary.r == 9, 'connexion : voiture et custom rechargées')

-- Récompense du pass de combat : l'origine 'pass' est enregistrée telle quelle (B2).
-- Testé en fin de fichier : 'autre' doit rester non possédée plus haut.
ok, statut = donner(1, 'autre', 'pass')
verifier(ok == true and statut == 'granted', 'véhicule remis par le pass : granted')
verifier(lignes['license:abc|autre'] == 'pass', 'origine pass conservée (pas remplacée par admin)')

-- Origine 'boutique' (pack acheté en coins) : enregistrée telle quelle, pas remplacée par 'admin'.
declares[#declares + 1] = { model = 'bq', label = 'Pack BQ' }
ok, statut = donner(1, 'bq', 'boutique')
verifier(ok == true and statut == 'granted', 'véhicule acheté en boutique : granted')
verifier(lignes['license:abc|bq'] == 'boutique', 'origine boutique conservée (pas remplacée par admin)')

print('Garage : voiture d’origine, possession, équipement et custom vérifiés')
