-- =============================================================================
--  Test de gf_vehicles : véhicule de base des modes (redzone, attaque) et sa
--  custom par défaut. Sans choix enregistré (custom.json), c'est le Bison HF
--  en noir intégral ; un choix enregistré dans custom/custom.json l'emporte.
--  Lancement : lua5.4 tests/lua/vehicule_base_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local base = root .. '/server-data/resources/[gunfight]/gf_vehicles/'

local commandes = {}

local function serveur(fichier)
    local global = {}
    local env = setmetatable({
        GetCurrentResourceName = function() return 'gf_vehicles' end,
        exports = setmetatable({}, { __call = function() end, __index = function() return {} end }),
        LoadResourceFile = function(_, chemin)
            if chemin == 'custom/custom.json' then return fichier end
            return nil
        end,
        SaveResourceFile = function() end,
        GlobalState = { set = function(_, cle, valeur) global[cle] = valeur end },
        RegisterCommand = function(nom) commandes[nom] = true end,
        RegisterNetEvent = function() end,
        AddEventHandler = function() end,
        json = { decode = function(texte)
            if texte == '{"default":{}}' then return { default = {} } end
            if texte == 'choix' then return { base = 'keyhawk', customs = { gbbisonhf = { primary = { r = 200, g = 0, b = 0 } } } } end
            return nil
        end, encode = function() return '{}' end },
        print = function() end,
    }, { __index = _G })
    for _, f in ipairs({ 'config.lua', 'server.lua' }) do
        assert(loadfile(base .. f, 't', env))()
    end
    return global
end

local g = serveur('{"default":{}}')
assert(g.gf_vehicle_base == 'gbbisonhf', 'véhicule de base par défaut : Bison HF')
local noir = g.gf_vehicle_customs.gbbisonhf
assert(noir, 'custom par défaut du Bison HF')
assert(noir.primary.r == 0 and noir.primary.g == 0 and noir.primary.b == 0, 'carrosserie noire')
assert(noir.secondary.r == 0 and noir.secondary.g == 0 and noir.secondary.b == 0, 'secondaire noire')
assert(noir.wheelColor == 0 and noir.pearl == 0, 'jantes et nacré noirs')
assert(noir.windowTint == 1, 'vitres noir intégral')

-- Un choix d'admin enregistré l'emporte sur le défaut.
local choisi = serveur('choix')
assert(choisi.gf_vehicle_base == 'keyhawk', 'véhicule choisi par un admin conservé')
assert(choisi.gf_vehicle_customs.gbbisonhf.primary.r == 200, 'custom choisie par un admin conservée')

-- Le menu admin du véhicule de base n'a plus de commande (F10 donne des voitures).
assert(not commandes.customveh, 'commande /customveh retirée')

print('Véhicule de base : Bison HF noir par défaut, choix admin respecté')
