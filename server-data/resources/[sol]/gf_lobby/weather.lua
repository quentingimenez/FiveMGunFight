-- Weather of the lobby scene. The stage hangs in the open sky (Config.Stage,
-- 1000 m up, nothing of the map around it), in front of a backdrop that never
-- changes. Left to the game:
--   - the rain of the current weather falls between the camera and the
--     characters (a ceiling drawn by script would not stop it: rain only
--     collides with the map);
--   - a storm or the night makes the characters dark, and lightning flashes
--     on them.
-- While the scene is presented, this client gets a fixed weather and hour
-- (Config.Stage.light) and no rain. Nothing is changed for the match that
-- follows: the overrides are removed, the weather and the clock of the game
-- were never touched.
--
-- SET_RAIN: 0.0 turns the rain and its sound off, -1.0 follows the weather.

GFLobbyWeather = {}

local RAIN_OFF = 0.0
local RAIN_OF_THE_WEATHER = -1.0
local CHECK_MS = 1000
local DEFAULT_LIGHT = { weather = 'EXTRASUNNY', hour = 12 }

local held = false
local watching = false

local function apply()
    local light = type(Config) == 'table' and type(Config.Stage) == 'table' and Config.Stage.light or DEFAULT_LIGHT
    SetOverrideWeather(light.weather)
    NetworkOverrideClockTime(light.hour, 0, 0)
    SetRainLevel(RAIN_OFF)
end

-- Another script may clear every override while the scene is still presented
-- (gf_thumbs at the end of its photos): the light is put back once it has let
-- go of the clock, never while it holds its own.
local function watch()
    if watching then return end
    watching = true
    CreateThread(function()
        while true do
            Wait(CHECK_MS)
            if not held then break end -- released during the wait
            if not NetworkIsClockTimeOverridden() then apply() end
        end
        watching = false
    end)
end

function GFLobbyWeather.hold()
    held = true
    apply()
    watch()
end

function GFLobbyWeather.release()
    held = false
    ClearOverrideWeather()
    NetworkClearClockTimeOverride()
    SetRainLevel(RAIN_OF_THE_WEATHER)
end
