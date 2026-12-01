-- =============================================================================
--  Tests de gf_stats/economie.lua : gains, multiplicateur, reprise, caisses.
--  Lancement : lua5.4 tests/lua/economie_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local base = root .. '/server-data/resources/[gunfight]/'
dofile(base .. 'gf_stats/economie.lua')
local E = GFEconomie

local reussis, echecs = 0, 0
local function verifier(nom, fonction)
    local ok, erreur = pcall(fonction)
    if ok then reussis = reussis + 1 else echecs = echecs + 1 print(('ECHEC  %s : %s'):format(nom, tostring(erreur))) end
end

verifier('multiplicateur : x1 puis x1,5 à 1 h, x2 à 2 h, x2,5 à 3 h et au-delà', function()
    assert(select(2, E.palier(0)) == 1)
    assert(select(2, E.palier(3599)) == 1)
    assert(select(2, E.palier(3600)) == 1.5)
    assert(select(2, E.palier(7200)) == 2)
    assert(select(2, E.palier(10800)) == 2.5)
    assert(select(2, E.palier(99999)) == 2.5)
end)

verifier('état : prochain palier et début du palier courant', function()
    local e = E.etat(4000)
    assert(e.mult == 1.5 and e.tierStart == 3600 and e.nextAt == 7200 and e.nextMult == 2)
    local fin = E.etat(20000)
    assert(fin.mult == 2.5 and fin.nextAt == nil and fin.nextMult == nil)
end)

verifier('gain : base multipliée et arrondie, jamais négative', function()
    assert(E.gain(5, 1.5) == 8)
    assert(E.gain(500, 2.5) == 1250)
    assert(E.gain(0, 2) == 0 and E.gain(-10, 2) == 0)
end)

verifier('ordre de grandeur : environ 5 000 trèfles en une dizaine de victoires en attaque', function()
    local partie = E.GAINS.attack_win + 5 * E.GAINS.attack_kill
    local parties = math.ceil(5000 / partie)
    assert(parties >= 6 and parties <= 12, 'parties nécessaires au x1 : ' .. parties)
    assert(E.GAINS.redzone_kill < E.GAINS.attack_kill, 'les éliminations en redzone rapportent très peu')
end)

verifier('reprise : temps gardé si absence de 5 min au plus, sinon remis à zéro', function()
    assert(E.reprise({ cumul = 4000, deconnecteA = 1000 }, 1000 + 300) == 4000)
    assert(E.reprise({ cumul = 4000, deconnecteA = 1000 }, 1000 + 301) == 0)
    assert(E.reprise(nil, 1000) == 0)
end)

verifier('tirage : respecte les poids et reste dans la caisse', function()
    local caisse = { armes = { { id = 'a', poids = 75 }, { id = 'b', poids = 25 } } }
    assert(E.tirer(caisse, 0).id == 'a')
    assert(E.tirer(caisse, 0.74).id == 'a')
    assert(E.tirer(caisse, 0.75).id == 'b')
    assert(E.tirer(caisse, 0.999999).id == 'b')
    assert(E.tirer(caisse, 5).id == 'b' and E.tirer(caisse, -1).id == 'a', 'aléa hors bornes')
    local c = E.chances(caisse)
    assert(c[1] == 75 and c[2] == 25)
end)

verifier('remboursement : moitié du prix pour une arme déjà possédée', function()
    assert(E.remboursement(1000) == 500 and E.remboursement(2500) == 1250)
end)

verifier('don admin : montant entier de 1 à 1 000 000, sinon refusé', function()
    assert(E.montantOffert(500) == 500 and E.montantOffert('250') == 250)
    assert(E.montantOffert(12.9) == 12, 'arrondi vers le bas')
    assert(E.montantOffert(1000000) == 1000000)
    assert(E.montantOffert(0) == nil and E.montantOffert(-5) == nil)
    assert(E.montantOffert(1000001) == nil and E.montantOffert('abc') == nil and E.montantOffert(nil) == nil)
end)

-- Catalogue réel : chaque arme des caisses existe, n'est pas une arme de départ
-- et vient d'une famille de coloris différente (sinon elle serait déjà possédée).
local function lire(chemin)
    local f = assert(io.open(chemin, 'r'))
    local texte = f:read('a')
    f:close()
    return texte
end
local config = lire(base .. 'gf_core/config.lua')
local coloris = lire(base .. 'gf_menu/html/data/coloris.json')

verifier('caisses : armes connues, hors armes de départ, une par famille', function()
    local depart = config:match('Config%.StarterWeapons%s*=%s*(%b{})')
    for _, caisse in ipairs(E.CAISSES) do
        assert(caisse.prix > 0 and #caisse.armes >= 3, caisse.id)
        assert(E.caisse(caisse.id) == caisse)
        local familles = {}
        for _, arme in ipairs(caisse.armes) do
            local nom = config:match('\n    ' .. arme.id .. "%s*=%s*{%s*name%s*=%s*'([%w_]+)'")
            assert(nom, 'arme inconnue : ' .. arme.id)
            assert(not depart:find("'" .. arme.id .. "'", 1, true), 'arme de départ : ' .. arme.id)
            local famille = coloris:match('"' .. nom .. '"%s*:%s*{[^}]-"famille"%s*:%s*"([%w_]+)"') or nom
            assert(not familles[famille], 'deux coloris de ' .. famille .. ' dans ' .. caisse.id)
            familles[famille] = true
            assert(({ commun = true, rare = true, epique = true, legendaire = true })[arme.rarete], arme.rarete)
        end
    end
    assert(E.caisse('inconnue') == nil)
end)

print(('Économie : %d test(s) réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
