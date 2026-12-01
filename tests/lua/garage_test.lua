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
local declares = {
    { model = 'base', label = 'Base' },
    { model = 'gt', label = 'GT', caisse = true, marque = 'Ford', rarete = 'epique' },
    { model = 'autre', label = 'Autre', caisse = true },
}

local env = setmetatable({
    exports = setmetatable({
        gf_vehicles = { GetVehicles = function() return declares end },
    }, { __call = function(_, nom, fn) exportes[nom] = fn end }),
    GlobalState = { gf_vehicle_base = 'base' },
    Player = function(src)
        return { state = { set = function(_, cle, valeur, replique)
            assert(cle == 'gf_vehicle' and replique == true, 'état répliqué gf_vehicle')
            etats[src] = valeur
        end } }
    end,
    GetResourceState = function() return 'started' end,
    GetPlayerName = function(src) return src == 1 and 'Joueur' or nil end,
    GetPlayerIdentifiers = function(src) return src == 1 and { 'license:abc' } or {} end,
    MySQL = {
        update = { await = function(requete, params)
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

print('Garage : voiture d\'origine, possession et équipement vérifiés')
