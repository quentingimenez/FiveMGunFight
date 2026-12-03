-- =============================================================================
--  gf_killcam - store.lua (serveur) : clips gardés en RAM pour les admins.
--  Expiration après KeepMs, plafonds MaxClips et MaxStoreChars (le plus ancien
--  part d'abord), liste sans données, lecture par id. Module pur : le temps est
--  passé en paramètre (maintenant, en ms).
--  Lancement (racine du dépôt) : lua5.4 tests/lua/killcam_store_test.lua
-- =============================================================================

local RACINE = os.getenv('GF_ROOT') or '.'
package.path = RACINE .. '/tests/lua/lib/?.lua;' .. package.path

local F = require('fivem')
local T = require('assert')

local RESSOURCE = 'server-data/resources/[gunfight]/gf_killcam/'

local sb = F.sandbox({ resource = 'gf_killcam' })
sb:load(RESSOURCE .. 'store.lua')
local S = sb.env.GFKillcamStore
if type(S) ~= 'table' then
    T.check(false, 'GFKillcamStore absent de store.lua')
    T.finish('killcam store')
end

local KEEP = 600000

-- Clés d'une table, triées.
local function cles(table_)
    local liste = {}
    for cle in pairs(table_) do liste[#liste + 1] = cle end
    table.sort(liste)
    return liste
end

-- Identifiants d'une liste d'entrées, dans l'ordre.
local function ids(liste)
    local resultat = {}
    for i, entree in ipairs(liste) do resultat[i] = entree.id end
    return resultat
end

-- Clip de test : champs de meta complets, sans identifiant.
local function clip(id, donnees, extra)
    local c = {
        id = id,
        data = donnees or ('GkXf' .. string.rep('A', 16)),
        killedAt = 1700000000000,
        killerName = 'Tueur', killerId = 2,
        victimName = 'Victime', victimId = 1,
        weapon = 24, mode = 'attack', durationMs = 8000,
    }
    for cle, valeur in pairs(extra or {}) do c[cle] = valeur end
    return c
end

-- ---------------------------------------------------------------- construction
T.check(type(S.nouveau({ keepMs = KEEP, maxClips = 100, maxChars = 1000 })) == 'table',
    'nouveau : options valides')
T.equal(S.nouveau(nil), nil, 'nouveau : options absentes refusées')
T.equal(S.nouveau({ keepMs = 0, maxClips = 1, maxChars = 1 }), nil, 'nouveau : keepMs nul refusé')
T.equal(S.nouveau({ keepMs = 1.5, maxClips = 1, maxChars = 1 }), nil, 'nouveau : keepMs non entier refusé')
T.equal(S.nouveau({ keepMs = KEEP, maxClips = 0, maxChars = 1 }), nil, 'nouveau : maxClips nul refusé')
T.equal(S.nouveau({ keepMs = KEEP, maxClips = 1 }), nil, 'nouveau : maxChars absent refusé')

-- ---------------------------------------------------------------- ajout
do
    local st = S.nouveau({ keepMs = KEEP, maxClips = 100, maxChars = 100000 })
    T.equal(st:ajouter(0, clip('k1-a')), true, 'ajouter : clip valide accepté')
    T.equal(st:ajouter(0, clip('k1-a')), false, 'ajouter : id déjà présent refusé')
    T.equal(st:ajouter(0, clip('k2-a', '')), false, 'ajouter : données vides refusées')
    T.equal(st:ajouter(0, clip('k3-a', 42)), false, 'ajouter : données non chaîne refusées')
    T.equal(st:ajouter(0, clip(42)), false, 'ajouter : id non chaîne refusé')
    T.equal(st:ajouter(0, nil), false, 'ajouter : clip absent refusé')
    T.deepEqual(ids(st:liste(0)), { 'k1-a' }, 'ajouter : seul le clip valide est gardé')
end

-- Aucun identifiant (licence, IP) n'est gardé ni listé : seuls les champs autorisés le sont.
do
    local st = S.nouveau({ keepMs = KEEP, maxClips = 100, maxChars = 100000 })
    st:ajouter(0, clip('k4-a', nil, { license = 'license:abc', ip = '10.0.0.1', identifiers = { 'steam:1' } }))
    local entree = st:liste(0)[1]
    T.deepEqual(cles(entree), cles({
        id = 1, killedAt = 1, killerName = 1, killerId = 1, victimName = 1, victimId = 1,
        weapon = 1, mode = 1, durationMs = 1, chars = 1,
    }), 'liste : seuls les champs autorisés, sans données ni identifiant')
    local detail = st:get('k4-a', 0)
    T.check(detail ~= nil, 'get : clip retrouvé par id')
    T.equal(detail and detail.license, nil, 'get : pas de licence')
    T.equal(detail and detail.ip, nil, 'get : pas d IP')
end

-- ---------------------------------------------------------------- liste et lecture
do
    local st = S.nouveau({ keepMs = KEEP, maxClips = 100, maxChars = 100000 })
    st:ajouter(0, clip('k1-a'))
    st:ajouter(100, clip('k2-a'))
    st:ajouter(200, clip('k3-a'))
    T.deepEqual(ids(st:liste(300)), { 'k3-a', 'k2-a', 'k1-a' }, 'liste : du plus récent au plus ancien')
    T.equal(st:liste(300)[1].chars, #clip('x').data, 'liste : longueur en caractères')
    T.equal(st:liste(300)[1].data, nil, 'liste : pas de données vidéo')

    local detail = st:get('k2-a', 300)
    T.equal(detail and detail.killerId, 2, 'get : champs du clip')
    T.equal(detail and #detail.data, #clip('x').data, 'get : données du clip')
    T.equal(st:get('inconnu', 300), nil, 'get : id inconnu')
    if detail then
        detail.data = 'modifié'
    end
    T.equal(#st:get('k2-a', 300).data, #clip('x').data, 'get : la copie rendue ne modifie pas le stock')
end

-- ---------------------------------------------------------------- expiration
do
    local st = S.nouveau({ keepMs = KEEP, maxClips = 100, maxChars = 100000 })
    st:ajouter(0, clip('k1-a'))
    st:ajouter(100000, clip('k2-a'))
    T.deepEqual(ids(st:liste(KEEP - 1)), { 'k2-a', 'k1-a' }, 'expiration : clip gardé à KeepMs moins 1 ms')
    T.deepEqual(ids(st:liste(KEEP)), { 'k2-a' }, 'expiration : clip effacé à KeepMs, l autre gardé')
    T.equal(st:get('k1-a', KEEP), nil, 'expiration : get refuse un clip expiré')
    local _, caracteres = st:bilan(KEEP)
    T.equal(caracteres, #clip('x').data, 'expiration : le budget de caractères est rendu')
end

-- ---------------------------------------------------------------- plafond de clips
do
    local st = S.nouveau({ keepMs = KEEP, maxClips = 3, maxChars = 100000 })
    st:ajouter(0, clip('k1-a'))
    st:ajouter(1, clip('k2-a'))
    st:ajouter(2, clip('k3-a'))
    st:ajouter(3, clip('k4-a'))
    T.deepEqual(ids(st:liste(4)), { 'k4-a', 'k3-a', 'k2-a' }, 'plafond : MaxClips atteint, le plus ancien évincé')
    T.equal(st:get('k1-a', 4), nil, 'plafond : clip évincé introuvable')
end

-- ---------------------------------------------------------------- plafond de caractères
do
    local st = S.nouveau({ keepMs = KEEP, maxClips = 100, maxChars = 100 })
    T.equal(st:ajouter(0, clip('k1-a', string.rep('A', 60))), true, 'plafond caractères : premier clip accepté')
    T.equal(st:ajouter(1, clip('k2-a', string.rep('B', 30))), true, 'plafond caractères : deuxième clip accepté')
    T.equal(st:ajouter(2, clip('k3-a', string.rep('C', 50))), true, 'plafond caractères : troisième clip accepté')
    T.deepEqual(ids(st:liste(3)), { 'k3-a', 'k2-a' }, 'plafond caractères : le plus ancien évincé jusqu à tenir')
    local _, caracteres = st:bilan(3)
    T.equal(caracteres, 80, 'plafond caractères : total gardé sous MaxStoreChars')
end
do
    local st = S.nouveau({ keepMs = KEEP, maxClips = 100, maxChars = 100 })
    st:ajouter(0, clip('k1-a', string.rep('A', 40)))
    T.equal(st:ajouter(1, clip('k2-a', string.rep('B', 101))), false,
        'plafond caractères : clip plus grand que le plafond refusé')
    T.deepEqual(ids(st:liste(1)), { 'k1-a' }, 'plafond caractères : rien d évincé pour un clip refusé')
    local nombre, caracteres = st:bilan(1)
    T.equal(nombre, 1, 'bilan : nombre de clips')
    T.equal(caracteres, 40, 'bilan : caractères gardés')
end

T.finish('killcam store')
