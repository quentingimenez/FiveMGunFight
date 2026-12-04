-- Weather of the lobby scene. The stage hangs in the open sky (Config.Stage,
-- 1000 m up, nothing of the map around it): nothing shelters it, so the rain
-- of the current weather falls between the camera and the characters. A
-- ceiling drawn by script would not stop it: rain only collides with the map.
--
-- SET_RAIN overrides the rain of this client only, whatever the weather:
-- 0.0 turns the rain and its sound off, -1.0 follows the weather again. The
-- weather itself is left alone, so the match that follows keeps it.

GFLobbyWeather = {}

local RAIN_OFF = 0.0
local RAIN_OF_THE_WEATHER = -1.0

function GFLobbyWeather.hideRain()
    SetRainLevel(RAIN_OFF)
end

function GFLobbyWeather.restoreRain()
    SetRainLevel(RAIN_OF_THE_WEATHER)
end
