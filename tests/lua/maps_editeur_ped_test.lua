-- =============================================================================
--  gf_maps: closing the editor must not drop the character of the lobby.
--  Run from the repository root: lua5.4 tests/lua/maps_editeur_ped_test.lua
--
--  /editor always puts the player in lobby mode (server.lua), where the stage is
--  in the void: only the freeze holds the ped. The real client.lua is loaded in
--  a fake FiveM whose natives keep the state of the ped.
-- =============================================================================

package.path = (os.getenv('GF_ROOT') or '.') .. '/tests/lua/lib/?.lua;' .. package.path
local T = require('assert')
local F = require('fivem')

local DIR = 'server-data/resources/[sol]/gf_maps/'
local ME = 100

local function vector(x, y, z) return { x = x, y = y, z = z } end

-- A fake game with one ped, as the lobby (or a match) left it.
local function newGame(mode, ped)
    local world = { mode = mode, ped = ped, layers = {}, log = {}, radar = nil }
    local function bool(value) return value and 1 or false end
    local globals = {
        vector2 = vector, vector3 = vector,
        LocalPlayer = { state = setmetatable({}, { __index = function(_, key)
            return key == 'gf_mode' and world.mode or nil
        end }) },
        PlayerPedId = function() return ME end,
        IsEntityPositionFrozen = function() return bool(world.ped.frozen) end,
        IsEntityVisible = function() return bool(world.ped.visible) end,
        GetEntityCoords = function() return vector(world.ped.x, world.ped.y, world.ped.z) end,
        FreezeEntityPosition = function(_, on) world.ped.frozen = on end,
        SetEntityInvincible = function(_, on) world.ped.invincible = on end,
        SetEntityVisible = function(_, on) world.ped.visible = on end,
        CreateCam = function() return 7 end,
        DisplayRadar = function(on) world.radar = on end,
    }
    for _, name in ipairs({
        'SetNuiFocusKeepInput', 'RenderScriptCams', 'DestroyCam', 'ClearFocus',
        'SetCamFov', 'SetCamCoord', 'SetCamRot', 'SetFocusPosAndVel', 'RegisterCommand',
    }) do globals[name] = function() end end

    local sb = F.sandbox({
        resource = 'gf_maps',
        globals = globals,
        exports = { gf_ui = {
            PushLayer = function(_, name) world.layers[#world.layers + 1] = name end,
            -- What the lobby sees when it takes the scene back.
            PopLayer = function(_, name)
                world.layers[#world.layers] = nil
                world.log[#world.log + 1] = {
                    name = name, frozen = world.ped.frozen, visible = world.ped.visible,
                }
            end,
        } },
    })
    for _, script in ipairs({ 'config.lua', 'camera.lua', 'client.lua' }) do sb:load(DIR .. script) end
    world.sb = sb
    return world
end

local function lobbyPed()
    return { x = 0.0, y = 0.0, z = 1000.0, frozen = true, visible = true, invincible = true }
end

local MAPS = { redzone = {}, attack = {} }

-- Each way of closing the editor.
local CLOSERS = {
    { 'close button', function(world) world.sb:nuiCall('close', {}) end },
    { 'test bridge', function(world) world.sb:emit('gf_testbridge:fermer', 'gf_maps') end },
}

for _, closer in ipairs(CLOSERS) do
    local message = 'lobby, ' .. closer[1]
    local world = newGame('lobby', lobbyPed())
    world.sb:emit('gf_maps:open', MAPS)
    T.equal(#world.layers, 1, message .. ': layer pushed')
    T.check(world.ped.frozen, message .. ': frozen while the editor is open')
    T.check(not world.ped.visible, message .. ': hidden while the editor is open')

    closer[2](world)
    T.equal(#world.layers, 0, message .. ': layer popped')
    T.check(world.ped.frozen, message .. ': still frozen after closing (the stage is in the void)')
    T.check(world.ped.visible, message .. ': visible again')
    T.check(world.ped.invincible, message .. ': still protected, as the lobby wants')
    T.check(not world.radar, message .. ': the radar stays hidden over the lobby')
    -- The lobby reacts to PopLayer: the ped must already be right at that time.
    T.equal(#world.log, 1, message .. ': one PopLayer')
    T.check(world.log[1].frozen, message .. ': frozen when the lobby takes over')
    T.check(world.log[1].visible, message .. ': visible when the lobby takes over')
end

-- Editing a map then leaving: same rule.
do
    local message = 'lobby, map edited then closed'
    local world = newGame('lobby', lobbyPed())
    world.sb:emit('gf_maps:open', MAPS)
    world.sb:nuiCall('startEdit', { kind = 'redzone' })
    world.sb:nuiCall('cancelEdit', {})
    T.check(world.ped.frozen, message .. ': frozen back on the list')
    world.sb:nuiCall('close', {})
    T.check(world.ped.frozen, message .. ': still frozen after closing')
    T.check(world.ped.visible, message .. ': visible again')
end

-- Opened twice (list refreshed): one layer, same result.
do
    local message = 'lobby, opened twice'
    local world = newGame('lobby', lobbyPed())
    world.sb:emit('gf_maps:open', MAPS)
    world.sb:emit('gf_maps:open', MAPS)
    T.equal(#world.layers, 1, message .. ': one layer')
    world.sb:nuiCall('close', {})
    T.check(world.ped.frozen, message .. ': still frozen after closing')
end

-- Outside the lobby the ped stands on the map: it is given back to the player.
for _, mode in ipairs({ 'redzone', 'attack' }) do
    local message = 'mode ' .. mode
    local world = newGame(mode, { x = 10.0, y = 20.0, z = 30.0, frozen = false, visible = true, invincible = false })
    world.sb:emit('gf_maps:open', MAPS)
    T.check(world.ped.frozen, message .. ': frozen while the editor is open')
    world.sb:nuiCall('close', {})
    T.check(not world.ped.frozen, message .. ': unfrozen after closing')
    T.check(world.ped.visible, message .. ': visible again')
    T.check(not world.ped.invincible, message .. ': no protection left behind')
    T.equal(world.radar, true, message .. ': radar back')
end

-- No mode yet (resource restart before gf_core answered): treated as the lobby,
-- where a fall cannot be undone by the player.
do
    local message = 'mode unknown'
    local world = newGame(nil, lobbyPed())
    world.sb:emit('gf_maps:open', MAPS)
    world.sb:nuiCall('close', {})
    T.check(world.ped.frozen, message .. ': still frozen after closing')
    T.check(world.ped.visible, message .. ': visible again')
end

T.finish('maps_editeur_ped')
