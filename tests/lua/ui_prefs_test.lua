-- =============================================================================
--  Préférences d'affichage du joueur, possédées par gf_ui : module pur
--  (prefs.lua), puis exports GetPrefs / SetPref, stockage KVP, message à la
--  page et événement local gf_ui:prefsChanged (client.lua).
--  Lancement (racine du dépôt) : lua5.4 tests/lua/ui_prefs_test.lua
-- =============================================================================

package.path = (os.getenv('GF_ROOT') or '.') .. '/tests/lua/lib/?.lua;' .. package.path
local T = require('assert')
local F = require('fivem')
local J = require('json')

local BASE = 'server-data/resources/[gunfight]/gf_ui/'
local TOUT = { hitmarker = true, killfeed = true, killcam = true }

-- ------------------------------------------------------------------ module pur
do
    local sb = F.sandbox({})
    sb:load(BASE .. 'prefs.lua')
    local P = sb.env.GFPrefs

    T.equal(type(P), 'table', 'GFPrefs est une table')
    T.deepEqual(P.CLES, { 'hitmarker', 'killfeed', 'killcam' }, 'clés connues, dans l\'ordre d\'affichage')

    -- Sans donnée ou avec une donnée illisible : tout est affiché.
    T.deepEqual(P.normaliser(nil), TOUT, 'normaliser(nil) : tout affiché')
    T.deepEqual(P.normaliser('x'), TOUT, 'normaliser(texte) : tout affiché')
    T.deepEqual(P.normaliser(12), TOUT, 'normaliser(nombre) : tout affiché')

    -- Seul un booléen compte ; une clé inconnue ne passe pas.
    T.deepEqual(P.normaliser({ hitmarker = false, killfeed = 'non', autre = 1 }),
        { hitmarker = false, killfeed = true, killcam = true }, 'normaliser : booléens seulement, clés connues seulement')
    T.deepEqual(P.normaliser({ hitmarker = false, killfeed = false, killcam = false }),
        { hitmarker = false, killfeed = false, killcam = false }, 'normaliser : tout masqué')

    -- definir rend une table neuve et ne touche pas à l'ancienne.
    local base = P.normaliser(nil)
    local nouvelles = P.definir(base, 'killfeed', false)
    T.deepEqual(nouvelles, { hitmarker = true, killfeed = false, killcam = true }, 'definir : une clé changée')
    T.equal(base.killfeed, true, 'definir : table de départ intacte')
    T.check(nouvelles ~= base, 'definir : table neuve')

    T.equal(P.definir(base, 'inconnu', false), nil, 'definir : clé inconnue refusée')
    T.equal(P.definir(base, 'killfeed', 1), nil, 'definir : valeur non booléenne refusée')
    T.equal(P.definir(base, 'killfeed', nil), nil, 'definir : valeur absente refusée')
    T.equal(P.definir(base, nil, true), nil, 'definir : clé absente refusée')
    T.deepEqual(P.definir(nil, 'killcam', false), { hitmarker = true, killfeed = true, killcam = false },
        'definir : sans table de départ, part des valeurs par défaut')
end

-- ------------------------------------------------------------------ client.lua
local function rien() return 0 end

-- Client de test : `kvp` est le texte déjà stocké sur le poste (nil : rien).
local function client(kvp)
    local stock = { ['gf_ui:prefs'] = kvp }
    local recus = {}
    local sb = F.sandbox({
        resource = 'gf_ui',
        globals = {
            json = J,
            joaat = function() return 1 end,
            RegisterCommand = rien, RegisterKeyMapping = rien, SetNuiFocusKeepInput = rien,
            GetResourceKvpString = function(cle) return stock[cle] end,
            SetResourceKvp = function(cle, valeur) stock[cle] = valeur end,
        },
    })
    sb:load(BASE .. 'layers.lua')
    sb:load(BASE .. 'prefs.lua')
    sb:load(BASE .. 'client.lua')
    sb.env.AddEventHandler('gf_ui:prefsChanged', function(prefs) recus[#recus + 1] = prefs end)
    return sb, stock, recus
end

local function messagesPrefs(sb)
    local liste = {}
    for _, message in ipairs(sb.nuiMessages) do
        if message.type == 'prefs' then liste[#liste + 1] = message end
    end
    return liste
end

-- Poste neuf : tout est affiché, et la page reçoit les préférences à sa demande.
do
    local sb = client(nil)
    T.equal(type(sb.provided.GetPrefs), 'function', 'export GetPrefs présent')
    T.equal(type(sb.provided.SetPref), 'function', 'export SetPref présent')
    T.deepEqual(sb.provided.GetPrefs(), TOUT, 'poste neuf : tout affiché')
    T.deepEqual(sb:nuiCall('prefs', {}), TOUT, 'callback NUI prefs : la page reçoit les préférences')

    -- GetPrefs rend une copie : la modifier ne change rien.
    sb.provided.GetPrefs().killfeed = false
    T.equal(sb.provided.GetPrefs().killfeed, true, 'GetPrefs rend une copie')
end

-- Changement : stocké sur le poste, envoyé à la page, annoncé aux ressources.
do
    local sb, stock, recus = client(nil)
    local rendu = sb.provided.SetPref('killfeed', false)
    local attendu = { hitmarker = true, killfeed = false, killcam = true }
    T.deepEqual(rendu, attendu, 'SetPref rend les préférences à jour')
    T.deepEqual(sb.provided.GetPrefs(), attendu, 'SetPref : GetPrefs suit')
    T.deepEqual(J.decode(stock['gf_ui:prefs']), attendu, 'SetPref : écrit dans le KVP gf_ui:prefs')
    T.deepEqual(messagesPrefs(sb), { { type = 'prefs', data = attendu } }, 'SetPref : la page est prévenue')
    T.deepEqual(recus, { attendu }, 'SetPref : gf_ui:prefsChanged émis avec les préférences')

    -- Refus : rien n'est écrit, rien n'est annoncé.
    local avant = stock['gf_ui:prefs']
    T.equal(sb.provided.SetPref('inconnu', false), nil, 'SetPref : clé inconnue refusée')
    T.equal(sb.provided.SetPref('killcam', 'non'), nil, 'SetPref : valeur non booléenne refusée')
    T.equal(stock['gf_ui:prefs'], avant, 'SetPref refusé : KVP inchangé')
    T.equal(#messagesPrefs(sb), 1, 'SetPref refusé : aucun message à la page')
    T.equal(#recus, 1, 'SetPref refusé : aucun événement')
end

-- Préférences déjà stockées : relues au chargement.
do
    local sb = client('{"hitmarker":false,"killcam":false}')
    T.deepEqual(sb.provided.GetPrefs(), { hitmarker = false, killfeed = true, killcam = false },
        'KVP existant : relu au chargement, clé manquante affichée')
end

-- Stockage abîmé : valeurs par défaut, sans erreur.
for _, texte in ipairs({ 'pas du json', '', '[1,2]', '"texte"', '{"hitmarker":"non"}' }) do
    local ok, sb = pcall(client, texte)
    T.check(ok, 'KVP abîmé (' .. texte .. ') : aucun plantage au chargement')
    if ok then T.deepEqual(sb.provided.GetPrefs(), TOUT, 'KVP abîmé (' .. texte .. ') : tout affiché') end
end

T.finish('ui_prefs')
