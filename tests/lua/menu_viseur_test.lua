-- =============================================================================
--  gf_menu : ouverture directe de l'onglet CROSSHAIR depuis les Paramètres du
--  lobby (événement local gf_menu:openCrosshair). Le menu se pose en calque
--  au-dessus du lobby, s'ouvre sur l'onglet demandé, et rend le calque en se
--  fermant. L'ouverture par Échap ne demande aucun onglet.
--  Lancement (racine du dépôt) : lua5.4 tests/lua/menu_viseur_test.lua
-- =============================================================================

package.path = (os.getenv('GF_ROOT') or '.') .. '/tests/lua/lib/?.lua;' .. package.path
local T = require('assert')
local F = require('fivem')

local pausePressed = false
local pousses, retires = {}, {}

local sb = F.sandbox({
    resource = 'gf_menu',
    exports = {
        gf_ui = {
            PushLayer = function(_, nom) pousses[#pousses + 1] = nom return true end,
            PopLayer = function(_, nom) retires[#retires + 1] = nom return true end,
        },
    },
    globals = {
        DisableFrontendThisFrame = function() end,
        DisableControlAction = function() end,
        SetNuiFocusKeepInput = function() end,
    },
    overrides = { IsDisabledControlJustPressed = function() return pausePressed end },
})

sb:load('server-data/resources/[gunfight]/gf_menu/config.lua')
sb:load('server-data/resources/[gunfight]/gf_menu/client.lua')

local function ouvertures()
    local liste = {}
    for _, message in ipairs(sb.nuiMessages) do
        if type(message) == 'table' and message.type == 'open' then liste[#liste + 1] = message end
    end
    return liste
end

local function demandesEtat()
    local n = 0
    for _, envoi in ipairs(sb.sent) do
        if envoi.nom == 'gf_menu:requestState' then n = n + 1 end
    end
    return n
end

T.check(sb.events['gf_menu:openCrosshair'] ~= nil, 'handler présent : gf_menu:openCrosshair')

-- Ouverture depuis le lobby : calque posé, focus pris, onglet demandé à la page.
sb:emit('gf_menu:openCrosshair')
T.deepEqual(pousses, { 'gf_menu' }, 'viseur : le menu pose son calque au-dessus du lobby')
T.deepEqual(sb.focus, { true, true }, 'viseur : le menu prend le focus et le curseur')
local ouvert = ouvertures()
T.equal(#ouvert, 1, 'viseur : un message open')
T.equal(ouvert[1] and type(ouvert[1].data) == 'table' and ouvert[1].data.onglet, 'crosshair',
    'viseur : la page reçoit l\'onglet crosshair')
T.equal(demandesEtat(), 1, 'viseur : l\'état est demandé au serveur comme à toute ouverture')

-- Déjà ouvert : un second appel ne repose ni calque ni message.
sb:emit('gf_menu:openCrosshair')
T.equal(#pousses, 1, 'viseur déjà ouvert : pas de second calque')
T.equal(#ouvertures(), 1, 'viseur déjà ouvert : pas de second message open')

-- Fermeture : calque rendu, focus rendu (le lobby reprend la main).
sb:nuiCall('ready', {})
local reponse = sb:nuiCall('close', {})
T.equal(type(reponse) == 'table' and reponse.ok, true, 'fermeture : la page reçoit ok')
T.deepEqual(retires, { 'gf_menu' }, 'fermeture : calque rendu une seule fois')
T.deepEqual(sb.focus, { false, false }, 'fermeture : focus rendu')

-- Échap en partie : ouverture ordinaire, sans onglet imposé.
sb.nuiMessages = {}
sb.now = sb.env.Config.ReopenDelayMs
pausePressed = true
local ok, err = pcall(sb.threads[1])
pausePressed = false
T.check(not ok and err == F.STOP, 'thread interrompu par Wait')
ouvert = ouvertures()
T.equal(#ouvert, 1, 'Échap : un message open')
T.equal(ouvert[1] and type(ouvert[1].data) == 'table' and ouvert[1].data.onglet, nil,
    'Échap : aucun onglet imposé')
T.equal(#pousses, 1, 'Échap : aucun calque posé (comportement inchangé)')

T.finish('menu_viseur')
