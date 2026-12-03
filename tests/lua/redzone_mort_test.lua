-- =============================================================================
--  Test de gf_redzone/client.lua : à la mort en redzone, la voiture du joueur
--  disparaît tout de suite et son corps peu après, gelé puis masqué sans
--  collision (invisible jusqu'à la réapparition). Une seule fois par mort ;
--  rien hors redzone.
--  Lancement : lua5.4 tests/lua/redzone_mort_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local base = root .. '/server-data/resources/[gunfight]/gf_redzone/'
local handlers, fils, minuteries = {}, {}, {}
local mort, voiture = false, 77
local suppressions, visible, collision = 0, true, true
-- Natifs posés sur le ped, dans l'ordre : gel, masquage, coupure de collision.
local journal = {}

local function ecouter(nom, fn)
    local precedent = handlers[nom]
    handlers[nom] = precedent and function(...) precedent(...) fn(...) end or fn
end

local env = setmetatable({
    Config = { Vehicle = 'bison' },
    exports = setmetatable({
        gf_core = {
            GetModeVehicle = function() return voiture end,
            DeleteModeVehicle = function() suppressions = suppressions + 1 voiture = nil end,
        },
    }, { __call = function() end }),
    RegisterNetEvent = function(nom, fn) if fn then ecouter(nom, fn) end end,
    AddEventHandler = ecouter,
    CreateThread = function(fn) fils[#fils + 1] = coroutine.create(fn) end,
    Wait = function() coroutine.yield() end,
    SetTimeout = function(ms, fn) minuteries[#minuteries + 1] = { ms = ms, fn = fn } end,
    PlayerPedId = function() return 10 end,
    PlayerId = function() return 0 end,
    GetActivePlayers = function() return { 0 } end,
    GetPlayerPed = function() return 10 end,
    GetEntityCoords = function() return { x = 0.0, y = 0.0, z = 0.0 } end,
    IsEntityDead = function() return mort end,
    IsPedInAnyVehicle = function() return false end,
    GetVehiclePedIsIn = function() return 0 end,
    FreezeEntityPosition = function(_, on) journal[#journal + 1] = 'gel:' .. tostring(on) end,
    SetEntityVisible = function(_, on) visible = on; journal[#journal + 1] = 'visible:' .. tostring(on) end,
    SetEntityCollision = function(_, on) collision = on; journal[#journal + 1] = 'collision:' .. tostring(on) end,
    vector2 = function(x, y)
        return setmetatable({ x = x, y = y }, {
            __sub = function(a, b) return { x = a.x - b.x, y = a.y - b.y } end,
        })
    end,
}, { __index = function(_, cle)
    if _G[cle] ~= nil then return _G[cle] end
    return function() return 0 end
end })
-- #(vector2 - vector2) : longueur du vecteur.
local mt = getmetatable(env.vector2(0, 0))
mt.__sub = function(a, b)
    return setmetatable({ x = a.x - b.x, y = a.y - b.y }, { __len = function(v) return math.sqrt(v.x ^ 2 + v.y ^ 2) end })
end

for _, fichier in ipairs({ 'regles.lua', 'client.lua' }) do
    assert(loadfile(base .. fichier, 't', env))()
end

local function image()
    for _, fil in ipairs(fils) do
        if coroutine.status(fil) == 'suspended' then
            local ok, erreur = coroutine.resume(fil)
            assert(ok, debug.traceback(fil, erreur))
        end
    end
end

local function echeances()
    local liste = minuteries
    minuteries = {}
    for _, m in ipairs(liste) do m.fn() end
end

-- Position d'un natif dans le journal (nil si absent), et nombre d'appels.
local function indice(evenement)
    for i, e in ipairs(journal) do
        if e == evenement then return i end
    end
    return nil
end

local function compte(evenement)
    local n = 0
    for _, e in ipairs(journal) do
        if e == evenement then n = n + 1 end
    end
    return n
end

local reussis = 0
local function verifier(condition, message)
    assert(condition, message)
    reussis = reussis + 1
end

-- Hors redzone (aucune carte) : la mort ne touche à rien.
mort = true
image()
echeances()
verifier(suppressions == 0 and visible and #journal == 0, 'hors redzone : ni voiture supprimée, ni corps gelé ni caché')

-- En redzone, vivant : rien.
mort = false
handlers['gf_redzone:map']({ name = 'test', center = { x = 0.0, y = 0.0, z = 0.0 }, radius = 50.0, garages = {} })
image()
verifier(suppressions == 0 and visible and #journal == 0, 'vivant : rien ne change, aucun natif posé sur le ped')

-- Mort : voiture supprimée tout de suite, corps gelé puis caché après le délai.
mort = true
image()
verifier(suppressions == 1, 'mort : voiture supprimée tout de suite')
verifier(visible, 'mort : le corps reste visible le temps de la chute')
echeances()
verifier(not visible and not collision, 'mort : corps caché après le délai')
-- Gelé avant la coupure de collision : sinon le corps tombe au travers du sol.
local gel, cache, coupure = indice('gel:true'), indice('visible:false'), indice('collision:false')
verifier(gel and cache and coupure and gel < cache and cache < coupure,
    'mort : gel, puis masquage, puis coupure de collision (ordre des natifs)')

-- Une seule fois par mort, même si la boucle repasse.
image()
image()
verifier(suppressions == 1 and #minuteries == 0, 'mort : nettoyage fait une seule fois')

-- Réapparition : la prochaine mort est de nouveau nettoyée, gel compris.
handlers['gf_core:spawned']()
voiture = 78
image()
verifier(suppressions == 2, 'après réapparition : la mort suivante est nettoyée')
echeances()
verifier(compte('gel:true') == 2, 'après réapparition : le corps suivant est gelé lui aussi')

print(('Mort en redzone : %d vérification(s) réussie(s)'):format(reussis))
