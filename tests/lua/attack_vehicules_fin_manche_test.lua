-- =============================================================================
--  Test de gf_attack/server.lua : à la fin d'une manche, les véhicules de la
--  manche disparaissent (gf_core:DeleteVehicle pour chaque joueur du match),
--  y compris celui d'un joueur mort laissé en place pendant la manche.
--  Lancement : lua5.4 tests/lua/attack_vehicules_fin_manche_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local base = root .. '/server-data/resources/[gunfight]/'
local handlers, commands = {}, {}
local supprimes = {}
local horloge = 0
local manchesFinies = 0
local fils = {}

local core = setmetatable({}, { __index = function(_, nom)
    if nom == 'DeleteVehicle' then
        return function(_, src) supprimes[#supprimes + 1] = src end
    end
    if nom == 'Peut' then return function() return true end end
    if nom == 'GetMode' then return function() return 'attack' end end
    if nom == 'GetSelectionSettings' then return function() return { count = 2 } end end
    return function() end
end })

local env
env = setmetatable({
    -- exports(nom, fn) déclare un export ; exports.res lit ceux des autres.
    exports = setmetatable({ gf_core = core }, {
        __call = function() end,
        __index = function()
            return setmetatable({}, { __index = function() return function() end end })
        end,
    }),
    AddEventHandler = function(name, fn) handlers[name] = fn end,
    RegisterNetEvent = function(name, fn) if fn then handlers[name] = fn end end,
    RegisterCommand = function(name, fn) commands[name] = fn end,
    GetGameTimer = function() return horloge end,
    GetPlayerName = function(src) return 'joueur' .. tostring(src) end,
    GetPlayers = function() return {} end,
    GetPlayerPed = function() return 0 end, -- aucun attaquant dans la zone
    GetResourceState = function() return 'missing' end,
    GetCurrentResourceName = function() return 'gf_attack' end,
    SetTimeout = function() end,
    -- La boucle de tic du serveur tourne en coroutine : Wait rend la main.
    CreateThread = function(fn) fils[#fils + 1] = coroutine.create(fn) end,
    Wait = function() coroutine.yield() end,
    TriggerEvent = function(name) if name == 'gf:roundEnded' then manchesFinies = manchesFinies + 1 end end,
    Player = function() return { state = { set = function() end } } end,
    LoadResourceFile = function() return nil end,
    vector3 = function(x, y, z) return { x = x, y = y, z = z } end,
    vec3 = function(x, y, z) return { x = x, y = y, z = z } end,
    json = { decode = function() return nil end, encode = function() return '{}' end },
}, { __index = function(_, key)
    local v = _G[key]
    if v ~= nil then return v end
    return function() end
end })

for _, f in ipairs({ 'gf_attack/config.lua', 'gf_attack/chrono.lua', 'gf_attack/rules.lua', 'gf_attack/server.lua' }) do
    assert(loadfile(base .. f, 't', env))()
end

-- Deux joueurs entrent, l'admin lance une manche de test.
handlers['gf:modeJoined'](1, 'attack')
handlers['gf:modeJoined'](2, 'attack')
commands['startround'](1, {})

-- Avance l'horloge seconde par seconde en faisant tourner la boucle de tic,
-- jusqu'à la phase de combat (sélection et placement passés).
local function avancer(secondes)
    for _ = 1, secondes do
        horloge = horloge + 1000
        for _, fil in ipairs(fils) do
            if coroutine.status(fil) == 'suspended' then
                local ok, erreur = coroutine.resume(fil)
                assert(ok, debug.traceback(fil, erreur))
            end
        end
    end
end
avancer(120)

-- On tue tour à tour chaque joueur jusqu'à la fin de la manche : un camp vidé
-- termine la manche (règles de AttackRules).
supprimes = {}
for _, victime in ipairs({ 1, 2 }) do
    avancer(1)
    handlers['gf:playerKilled'](victime, nil, 0, 'attack')
end

assert(manchesFinies == 1, 'la manche doit être terminée par les règles (' .. manchesFinies .. ')')
local vus = {}
for _, src in ipairs(supprimes) do vus[src] = true end
assert(vus[1] and vus[2], 'fin de manche : les véhicules des deux joueurs doivent être supprimés ('
    .. #supprimes .. ' suppression(s))')
print('Attaque : véhicules supprimés à la fin de la manche')
