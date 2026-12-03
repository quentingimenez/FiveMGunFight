-- =============================================================================
--  Touche du classement, de gf_ui au serveur de la redzone : gf_ui/client.lua
--  prévient le mode (gf_ui:scoreboardOpen), gf_redzone/client.lua demande ou
--  arrête le tableau complet. Hors redzone (lobby, attaque), rien ne part.
--  Lancement : lua5.4 tests/lua/ui_scoreboard_open_test.lua
-- =============================================================================

local RACINE = os.getenv('GF_ROOT') or '.'
package.path = RACINE .. '/tests/lua/lib/?.lua;' .. package.path
local F = require('fivem')
local T = require('assert')

local BASE = 'server-data/resources/[gunfight]/'
local commandes = {}

local function rien() return 0 end
local sb = F.sandbox({
    resource = 'gf_ui',
    globals = {
        joaat = function() return 1 end,
        RegisterCommand = function(nom, fn) commandes[nom] = fn end,
        RegisterKeyMapping = rien, SetNuiFocusKeepInput = rien,
        GetResourceKvpString = function() return nil end,
        PlayerPedId = rien, RemoveBlip = rien, AddBlipForRadius = rien, AddBlipForCoord = rien,
        SetBlipColour = rien, SetBlipAlpha = rien, SetBlipSprite = rien, SetBlipRoute = rien,
        SetBlipRouteColour = rien, BeginTextCommandSetBlipName = rien,
        AddTextComponentSubstringPlayerName = rien, EndTextCommandSetBlipName = rien,
    },
})
sb:load(BASE .. 'gf_ui/layers.lua')
sb:load(BASE .. 'gf_ui/prefs.lua')
sb:load(BASE .. 'gf_ui/client.lua')
sb:load(BASE .. 'gf_redzone/regles.lua')
sb:load(BASE .. 'gf_redzone/client.lua')

local function appuyer()
    sb.sent, sb.nuiMessages = {}, {}
    commandes['+gf_scoreboard']()
end
local function relacher()
    sb.sent, sb.nuiMessages = {}, {}
    commandes['-gf_scoreboard']()
end

-- Au lobby ou en attaque : la page s'affiche, le serveur n'est pas sollicité.
appuyer()
T.deepEqual(sb.nuiMessages, { { type = 'scoreboard_visible', visible = true } }, 'hors redzone : affiché')
T.equal(#sb.sent, 0, 'hors redzone : rien au serveur')
relacher()
T.deepEqual(sb.nuiMessages, { { type = 'scoreboard_visible', visible = false } }, 'hors redzone : masqué')
T.equal(#sb.sent, 0, 'hors redzone : rien au serveur à la fermeture')

-- En redzone : une demande à l'ouverture, un arrêt à la fermeture.
sb:emit('gf_redzone:map', { name = 'test', center = { x = 0.0, y = 0.0, z = 0.0 }, radius = 50.0 })
appuyer()
T.deepEqual(sb.nuiMessages, { { type = 'scoreboard_visible', visible = true } }, 'redzone : affiché tout de suite')
T.deepEqual(sb.sent, { { nom = 'gf_redzone:scoreboard', args = { true } } }, 'redzone : tableau complet demandé')
relacher()
T.deepEqual(sb.nuiMessages, { { type = 'scoreboard_visible', visible = false } }, 'redzone : masqué')
T.deepEqual(sb.sent, { { nom = 'gf_redzone:scoreboard', args = { false } } }, 'redzone : envois complets arrêtés')

-- Fin de partie : le serveur sait déjà que tous regardent, aucune demande.
sb.sent = {}
sb:emit('gf_ui:scoreboard_show', 15000)
sb:advance(15000)
T.equal(#sb.sent, 0, 'fin de partie : aucune demande')

-- Retour au lobby : plus rien.
sb:emit('gf_core:modeChanged', 'lobby')
appuyer()
T.equal(#sb.sent, 0, 'après la redzone : rien au serveur')

T.finish('touche du classement')
