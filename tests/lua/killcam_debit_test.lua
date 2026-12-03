-- =============================================================================
--  gf_killcam - débit d'envoi latent (debit.lua) : débit à demander à FXServer
--  pour que les morceaux d'un clip restent sous la limite de fragments par
--  seconde (rateLimiter_latentEventFlood), et durée d'un envoi. Module pur,
--  partagé par le serveur et le client : aucune fonction FiveM.
--  Lancement (racine du dépôt) : lua5.4 tests/lua/killcam_debit_test.lua
--  GF_ROOT = racine du dépôt si le script est lancé depuis ailleurs.
-- =============================================================================

local RACINE = os.getenv('GF_ROOT') or '.'
package.path = RACINE .. '/tests/lua/lib/?.lua;' .. package.path

local F = require('fivem')
local T = require('assert')

local RESSOURCE = 'server-data/resources/[gunfight]/gf_killcam/'
local PLAFOND = 700000

local sb = F.sandbox({ resource = 'gf_killcam' })
local charge, erreur = pcall(sb.load, sb, RESSOURCE .. 'debit.lua')
T.check(charge, 'debit.lua se charge : ' .. tostring(erreur))
-- Module absent : chaque cas échoue à son tour, sans interrompre les autres.
local D = sb.env.GFKillcamDebit or {}

-- Erreur levée par un cas : signalée, sans interrompre les autres.
local function scenario(nom, fn)
    local ok, err = pcall(fn)
    if not ok then T.check(false, nom .. ' : erreur ' .. tostring(err)) end
end

-- ---------------------------------------------------------------- constantes
scenario('constantes', function()
    T.equal(D.OCTETS_FRAGMENT, 2047, 'constantes : fragment de 2047 octets')
    T.equal(D.MARGE, 0.6, 'constantes : marge de 0,6 sur la limite')
end)

-- ---------------------------------------------------------------- exemples
-- Limite 150 (défaut de FXServer) : latence 12 ms, 170583 o/s. Limite 600 (server.cfg) :
-- latence 3 ms, 682333 o/s.
scenario('exemples', function()
    T.equal(D.sur(150, PLAFOND), 170583, 'exemple : limite 150 donne 170583 o/s')
    T.equal(D.sur(600, PLAFOND), 682333, 'exemple : limite 600 donne 682333 o/s')
    T.equal(math.type(D.sur(600, PLAFOND)), 'integer', 'exemple : débit entier')
    T.equal(D.sur(150, 786432), 170583, 'exemple : plafond au-dessus, débit inchangé')
    T.equal(D.sur(5000, PLAFOND), PLAFOND, 'exemple : plafond atteint')
    T.equal(D.sur(600, 100000), 100000, 'exemple : plafond bas')
end)

-- ---------------------------------------------------------------- limite invalide
-- Pas un nombre, NaN ou négative : repli sur 150. sur ne convertit pas les chaînes ;
-- le serveur le fait avec tonumber avant d'appeler sur.
scenario('limite invalide', function()
    T.equal(D.sur(nil, PLAFOND), 170583, 'limite invalide : absente, repli sur 150')
    T.equal(D.sur('abc', PLAFOND), 170583, 'limite invalide : texte, repli sur 150')
    T.equal(D.sur('600', PLAFOND), 170583, 'limite invalide : chaîne numérique non convertie, repli sur 150')
    T.equal(D.sur(0, PLAFOND), 170583, 'limite invalide : zéro, repli sur 150')
    T.equal(D.sur(-5, PLAFOND), 170583, 'limite invalide : négative, repli sur 150')
    T.equal(D.sur(0 / 0, PLAFOND), 170583, 'limite invalide : NaN, repli sur 150')
end)

-- ---------------------------------------------------------------- garantie
-- Pour chaque limite de 10 à 5000 et des plafonds variés, le débit demandé ne dépasse
-- pas le plafond, et le débit réel (latence entière, calculée comme FXServer) reste
-- sous la cible limite × MARGE. Les limites fractionnaires à la borne d'une latence
-- entière (1000 / (0,6 × 890) : 2047000 / 890 tombe pile sur 2300) en font partie.
scenario('garantie : débit réel sous la cible', function()
    local plafonds = { 1, 1000, 20000, 170583, 682333, PLAFOND, 786432, 2047000, 10000000 }
    local limites = { 1.873, 1000 / (0.6 * 890), 1000 / (0.6 * 23) }
    for limite = 10, 5000 do
        limites[#limites + 1] = limite
    end
    local premier = nil
    for _, limite in ipairs(limites) do
        for _, plafond in ipairs(plafonds) do
            local bps = D.sur(limite, plafond)
            local latence = math.max(1, math.floor(1000 / (bps / D.OCTETS_FRAGMENT)))
            local reel = 1000 / latence
            local fautif = bps < 1 or bps > plafond or reel > limite * D.MARGE * (1 + 1e-12)
            if fautif and premier == nil then
                premier = ('limite %.17g, plafond %d : %s o/s, %.6f f/s réels pour une cible de %.6f')
                    :format(limite, plafond, tostring(bps), reel, limite * D.MARGE)
            end
        end
    end
    T.check(premier == nil, 'garantie : ' .. tostring(premier))
end)

-- ---------------------------------------------------------------- monotonie
-- Une limite plus haute ne donne jamais un débit plus bas.
scenario('monotonie', function()
    local precedent = nil
    local ok = true
    for limite = 10, 5000 do
        local bps = D.sur(limite, PLAFOND)
        if precedent ~= nil and bps < precedent then ok = false end
        precedent = bps
    end
    T.check(ok, 'monotonie : le débit baisse quand la limite monte')
end)

-- ---------------------------------------------------------------- durée d'un envoi
-- Un morceau plein de 131072 caractères prend ceil(131072 × 1000 / débit) ms.
scenario('durée', function()
    T.equal(D.dureeMs(131072, 682333), 193, 'durée : morceau plein à 682333 o/s, 193 ms')
    T.equal(D.dureeMs(131072, 170583), 769, 'durée : morceau plein à 170583 o/s, 769 ms')
    T.equal(D.dureeMs(10, 682333), 1, 'durée : morceau de 10 caractères, 1 ms')
    T.equal(D.dureeMs(1000, 1000), 1000, 'durée : division exacte, sans arrondi en plus')
    T.equal(D.dureeMs(0, 1000), 0, 'durée : rien à envoyer')
    T.equal(math.type(D.dureeMs(131072, 682333)), 'integer', 'durée : valeur entière')
end)

T.finish('killcam debit')
