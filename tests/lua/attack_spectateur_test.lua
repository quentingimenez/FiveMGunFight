-- =============================================================================
--  Test de gf_attack/client.lua : après une manche passée en spectateur, la
--  nouvelle apparition laisse le joueur VISIBLE.
--  Le jeu, en quittant la vue spectateur (NetworkSetInSpectatorMode false),
--  remet la visibilité mémorisée à son entrée : invisible, car gf_core masque
--  le mort. Le bouchon ci-dessous reproduit ce comportement.
--  Lancement : lua5.4 tests/lua/attack_spectateur_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local handlers, threads = {}, {}
-- Plusieurs écouteurs par événement, appelés dans l'ordre (comme FiveM).
local function ecouter(name, fn)
    local precedent = handlers[name]
    handlers[name] = precedent and function(...) precedent(...) fn(...) end or fn
end
local visible, memorise = true, nil

local env = setmetatable({
    Config = { Items = {}, MapFillAlpha = 0 },
    LocalPlayer = { state = { gf_team = 'B' } },
    Player = function() return { state = { gf_team = 'B', gf_alive = true } } end,
    RegisterNetEvent = function(name, fn) if fn then ecouter(name, fn) end end,
    AddEventHandler = ecouter,
    CreateThread = function(fn) threads[#threads + 1] = coroutine.create(fn) end,
    Wait = function() coroutine.yield() end,
    PlayerId = function() return 0 end,
    GetGameTimer = function() return 0 end,
    PlayerPedId = function() return 10 end,
    GetActivePlayers = function() return { 0, 1 } end,
    GetPlayerServerId = function(pid) return pid + 1 end,
    GetPlayerFromServerId = function(sid) return sid - 1 end,
    GetPlayerPed = function(pid) return 10 + pid end,
    GetPlayerName = function() return 'allie' end,
    GetEntityCoords = function() return { x = 0.0, y = 0.0, z = 0.0 } end,
    SetEntityVisible = function(_, on) visible = on end,
    NetworkSetInSpectatorMode = function(on)
        if on then memorise = visible else visible = memorise end
    end,
}, { __index = function(_, key) return _G[key] or function() end end })

assert(loadfile(root .. '/server-data/resources/[gunfight]/gf_attack/client.lua', 't', env))()

local function image()
    for _, thread in ipairs(threads) do
        if coroutine.status(thread) == 'suspended' then
            local ok, erreur = coroutine.resume(thread)
            assert(ok, debug.traceback(thread, erreur))
        end
    end
end

handlers['gf_attack:zone']({
    name = 'test', defenders = 'A', phase = 'live', damage = 0, radius = 15,
    center = { x = 0.0, y = 0.0, z = 0.0 },
    points = { { x = -10, y = -10, z = 0 }, { x = 10, y = -10, z = 0 }, { x = 10, y = 10, z = 0 } },
})
image()

-- Mort en manche 1 : gf_core masque le joueur, gf_attack le met en spectateur.
visible = false
handlers['gf_attack:spectate'](true)
image()
assert(memorise == false, 'la vue spectateur doit être active sur un allié')

-- Manche 2 (changement de camp) : gf_core rend le joueur visible, puis émet spawned.
visible = true
handlers['gf_core:spawned']({ spectator = false })
assert(visible == true, 'le joueur doit rester visible après la sortie du mode spectateur')

print('Spectateur de l attaque : joueur visible à la manche suivante')
