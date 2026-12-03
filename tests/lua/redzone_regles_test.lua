-- =============================================================================
--  Tests des règles partagées de la redzone (gf_redzone/regles.lua) et de
--  l'anti-écrasement (gf_core/ecrasement.lua).
--  Lancement : lua5.4 tests/lua/redzone_regles_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local base = root .. '/server-data/resources/[gunfight]/'
dofile(base .. 'gf_redzone/regles.lua')
dofile(base .. 'gf_core/ecrasement.lua')
local R, E = GFRedzoneRegles, GfEcrasement

local reussis, echecs = 0, 0
local function verifier(nom, fonction)
    local ok, erreur = pcall(fonction)
    if ok then reussis = reussis + 1 else echecs = echecs + 1 print(('ECHEC  %s : %s'):format(nom, tostring(erreur))) end
end

verifier('dégâts : les deux joueurs dans la zone, tireur à pied', function()
    assert(R.degatsAutorises(-20, -5, false, R.MARGE_TIREUR_SERVEUR))
    assert(not R.degatsAutorises(-20, -5, true, R.MARGE_TIREUR_SERVEUR), 'tir depuis un véhicule')
    assert(not R.degatsAutorises(-20, 10, false, R.MARGE_TIREUR_SERVEUR), 'victime dehors')
    assert(not R.degatsAutorises(10, -5, false, R.MARGE_TIREUR_SERVEUR), 'tireur dehors')
    assert(not R.degatsAutorises(nil, -5, false, R.MARGE_TIREUR_SERVEUR), 'position inconnue')
    assert(not R.degatsAutorises(-20, nil, false, R.MARGE_TIREUR_SERVEUR), 'victime inconnue')
end)

verifier('dégâts : la victime dans un véhicule reste touchable', function()
    -- La règle ne regarde que le véhicule du tireur : un occupant dans la zone se touche.
    assert(R.degatsAutorises(-20, -5, false, R.MARGE_TIREUR_CLIENT))
end)

verifier('régression : la victime dehors n\'est jamais touchée, même au ras du bord', function()
    -- Bug signalé : un joueur dans la zone tuait un joueur qui n\'y était pas.
    assert(not R.degatsAutorises(-10, 0.01, false, R.MARGE_TIREUR_SERVEUR), '1 cm dehors')
    assert(not R.degatsAutorises(-10, 0.5, false, R.MARGE_TIREUR_SERVEUR), '0,5 m dehors')
    assert(not R.degatsAutorises(-10, 0.5, false, R.MARGE_TIREUR_CLIENT), '0,5 m dehors, vu du client')
    assert(not R.degatsAutorises(-10, 1.5, false, R.MARGE_TIREUR_SERVEUR), '1,5 m dehors')
end)

verifier('franchissement : la marge exigée suit la vitesse de sortie', function()
    -- La position échantillonnée par le serveur retarde sur la position réelle :
    -- plus la victime sort vite, plus il faut la voir loin du bord.
    assert(R.franchissement(0) >= R.franchissement(3), 'marge non décroissante à 3 m/s')
    assert(R.franchissement(3) > R.franchissement(7), 'marge non décroissante à 7 m/s')
    assert(R.franchissement(0) <= 0, 'une victime immobile doit être franchement dedans')
    assert(R.franchissement(7) <= -1.5, 'un sprint vers l\'extérieur demande plus d\'un mètre')
    assert(R.franchissement(-7) == R.franchissement(0), 'rentrer ne réduit pas la marge')
end)

verifier('sortie en cours de combat : la victime qui court vers l\'extérieur est refusée', function()
    -- 0,5 m dedans à 7 m/s : elle peut être dehors au moment où le coup est appliqué.
    assert(not R.degatsAutorises(-10, -0.5, false, R.MARGE_TIREUR_SERVEUR, 7.0))
    -- 3 m dedans à 7 m/s : elle reste dedans.
    assert(R.degatsAutorises(-10, -3.0, false, R.MARGE_TIREUR_SERVEUR, 7.0))
end)

verifier('sortie en véhicule : la borne de vitesse couvre le retard d\'une voiture', function()
    -- Le clamp du serveur (VITESSE_MAX) doit dépasser la vitesse d'un véhicule :
    -- au-delà, la marge n'absorbe plus le retard (vitesse x latence) et un
    -- passager qui roule hors zone resterait touchable plusieurs mètres dehors.
    assert(R.VITESSE_MAX >= 30, 'la borne doit couvrir une voiture qui sort vite')
    assert(not R.degatsAutorises(-10, -5, false, R.MARGE_TIREUR_SERVEUR, 30.0), 'voiture sortant à 30 m/s, 5 m dedans')
    assert(R.degatsAutorises(-10, -15, false, R.MARGE_TIREUR_SERVEUR, 30.0), 'voiture sortant à 30 m/s, 15 m dedans')
end)

verifier('entrée en cours de combat : la victime qui rentre reste touchable', function()
    -- La position échantillonnée est une borne haute quand elle se rapproche.
    assert(R.degatsAutorises(-10, -0.3, false, R.MARGE_TIREUR_SERVEUR, -7.0))
    assert(not R.degatsAutorises(-10, 0.3, false, R.MARGE_TIREUR_SERVEUR, -7.0), 'encore dehors')
end)

verifier('tireur : tolérance de latence côté serveur, aucune côté client', function()
    assert(R.MARGE_TIREUR_CLIENT < R.MARGE_TIREUR_SERVEUR)
    -- Un tireur vu à 0,5 m dehors par le serveur était dedans au moment du tir.
    assert(R.degatsAutorises(0.5, -10, false, R.MARGE_TIREUR_SERVEUR), 'latence du tireur')
    assert(not R.degatsAutorises(0.5, -10, false, R.MARGE_TIREUR_CLIENT), 'le client bloque dès la ligne')
    assert(not R.degatsAutorises(2.0, -10, false, R.MARGE_TIREUR_SERVEUR), 'tireur à 2 m dehors')
end)

verifier('victimeTouchable : la même règle pour la victime seule', function()
    assert(R.victimeTouchable(-5, 0), 'immobile dedans')
    assert(not R.victimeTouchable(0.2, 0), 'immobile dehors')
    assert(not R.victimeTouchable(-0.5, 7), 'sort en courant')
    assert(R.victimeTouchable(-3, 7), 'sort de loin')
    assert(not R.victimeTouchable(nil, 0), 'position inconnue')
end)

verifier('anti-écrasement : véhicule proche et en mouvement, en redzone et en attaque', function()
    assert(E.couper('redzone', 5, 10) and E.couper('attack', 5, 10))
    assert(not E.couper('lobby', 5, 10), 'lobby non concerné')
    assert(not E.couper('redzone', 5, 0.5), 'véhicule à l arrêt : solide, touchable aux balles')
    assert(not E.couper('redzone', 40, 10), 'véhicule loin : solide, touchable aux balles')
end)

print(('Règles de la redzone : %d test(s) réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
