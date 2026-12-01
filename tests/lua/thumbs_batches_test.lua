-- Les délais réseau ne doivent jamais faire passer une photo existante pour absente.
-- Une photo livrée avec la ressource (fichier local) ne passe jamais par le serveur,
-- sauf si elle a été refaite pendant la session (gf_thumbs:updated).
local root = os.getenv('GF_ROOT') or '.'
local path = root .. '/server-data/resources/[gunfight]/gf_thumbs/'
local handlers, exported, batches = {}, {}, {}
local timeout, fail = nil, false
local fichiers = { ['thumbs/weapons/LOCAL1.png'] = '_PNG' }
local stub = function() end
local env = setmetatable({
    Config = { AutoCapture = false, Folder = 'thumbs' },
    GetCurrentResourceName = function() return 'gf_thumbs' end,
    LoadResourceFile = function(res, chemin) return res == 'gf_thumbs' and fichiers[chemin] or nil end,
    LocalPlayer = { state = {} },
    exports = setmetatable({}, { __call = function(_, name, fn) exported[name] = fn end }),
    RegisterNetEvent = function(name, fn) handlers[name] = fn end,
    RegisterNUICallback = stub, CreateThread = stub,
    GetResourceKvpString = stub,
    vector3 = function(x, y, z) return { x = x, y = y, z = z } end,
    Wait = stub,
    promise = { new = function()
        return { resolve = function(self, value) self.value = value end }
    end },
    SetTimeout = function(_, fn) timeout = fn end,
    Citizen = { Await = function(p)
        if not p.value then timeout() end
        return p.value
    end },
    TriggerServerEvent = function(name, req, kind, ids)
        if name ~= 'gf_thumbs:request' then return end
        batches[#batches + 1] = #ids
        if fail then return end
        local result = {}
        for _, id in ipairs(ids) do result[id] = 'photo-' .. id end
        handlers['gf_thumbs:data'](req, kind, result)
    end,
}, { __index = _G })
-- FiveM utilise p:resolve(...), la fonction stockée reçoit implicitement p.
assert(loadfile(root .. '/server-data/resources/[gunfight]/gf_core/crash_marker.lua', 't', env))()
env.GetGameTimer = env.GetGameTimer or function() return 0 end
env.GlobalState = env.GlobalState or {}
assert(loadfile(root .. '/server-data/resources/[gunfight]/gf_thumbs/index.lua', 't', env))()
assert(loadfile(path .. 'client.lua', 't', env))()
local ids = {}
for i = 1, 20 do ids[i] = tostring(i) end
local photos, complete = exported.Get('weapons', ids)
assert(complete and photos['20'] == 'photo-20', 'toutes les photos')
assert(#batches == 3 and batches[1] == 8 and batches[2] == 8 and batches[3] == 4, 'lots limités')
fail = true
local missing, ok = exported.Get('weapons', { 'late' })
assert(not ok and not missing.late, 'délai signalé')
fail = false
local retried, success = exported.Get('weapons', { 'late' })
assert(success and retried.late == 'photo-late', 'nouvel essai après délai')
batches = {}
local locales = exported.Get('weapons', { 'LOCAL1' })
assert(locales.LOCAL1 == 'https://cfx-nui-gf_thumbs/thumbs/weapons/LOCAL1.png', 'photo locale : ' .. tostring(locales.LOCAL1))
assert(#batches == 0, 'photo locale servie sans requête')
handlers['gf_thumbs:updated']('weapons', 'LOCAL1')
local refaite = exported.Get('weapons', { 'LOCAL1' })
assert(refaite.LOCAL1 == 'photo-LOCAL1' and #batches == 1, 'photo refaite demandée au serveur')
print('Photos : lots, reprise après délai et photos locales vérifiés')
