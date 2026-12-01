-- =============================================================================
--  Test de gf_inventory/garage.lua : véhicules possédés par joueur (gagnés en
--  caisse), lus par le garage du casier.
--  Lancement : lua5.4 tests/lua/garage_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local exportes = {}
local lignes = {} -- [identifier .. '|' .. model] = origin
local declares = {
    { model = 'base', label = 'Base' },
    { model = 'gt', label = 'GT', caisse = true, marque = 'Ford', rarete = 'epique' },
}

local env = setmetatable({
    exports = setmetatable({
        gf_vehicles = { GetVehicles = function() return declares end },
    }, { __call = function(_, nom, fn) exportes[nom] = fn end }),
    GetResourceState = function() return 'started' end,
    GetPlayerName = function(src) return src == 1 and 'Joueur' or nil end,
    GetPlayerIdentifiers = function(src) return src == 1 and { 'license:abc' } or {} end,
    MySQL = {
        update = { await = function(_, params)
            local cle = params[1] .. '|' .. params[2]
            if lignes[cle] then return 0 end
            lignes[cle] = params[3]
            return 1
        end },
        query = { await = function(_, params)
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

local function verifier(c, m) assert(c, m) end

local ok, statut = donner(1, 'gt', 'crate')
verifier(ok == true and statut == 'granted', 'véhicule gagné : granted')
verifier(lignes['license:abc|gt'] == 'crate', 'enregistré avec son origine')
ok, statut = donner(1, 'gt', 'crate')
verifier(ok == true and statut == 'already', 'déjà possédé : already')
ok, statut = donner(1, 'inconnu', 'crate')
verifier(ok == false and statut == 'unknown', 'véhicule non déclaré refusé')
ok, statut = donner(2, 'gt', 'crate')
verifier(ok == false and statut == 'offline', 'joueur absent refusé')
local liste = garage(1)
verifier(#liste == 1 and liste[1].model == 'gt' and liste[1].label == 'GT', 'garage : véhicules possédés avec leur nom')
verifier(#garage(2) == 0, 'garage vide pour un inconnu')
verifier(liste[1].marque == 'Ford' and liste[1].rarete == 'epique', 'garage : marque et rareté pour le casier')
verifier(env.GFGarage and env.GFGarage.possedes(1)[1].model == 'gt', 'GFGarage.possedes partagé avec server.lua')

print('Garage : véhicules possédés vérifiés')
