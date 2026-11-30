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
    assert(R.degatsAutorises(-20, -5, false, R.MARGE_SERVEUR))
    assert(not R.degatsAutorises(-20, -5, true, R.MARGE_SERVEUR), 'tir depuis un véhicule')
    assert(not R.degatsAutorises(-20, 10, false, R.MARGE_SERVEUR), 'victime dehors')
    assert(not R.degatsAutorises(10, -5, false, R.MARGE_SERVEUR), 'tireur dehors')
    assert(not R.degatsAutorises(nil, -5, false), 'position inconnue')
end)

verifier('dégâts : la victime dans un véhicule reste touchable', function()
    -- La règle ne regarde que le véhicule du tireur : un occupant dans la zone se touche.
    assert(R.degatsAutorises(-20, -5, false, R.MARGE_CLIENT))
end)

verifier('marges : le client est plus strict que le serveur au bord', function()
    assert(R.MARGE_CLIENT < R.MARGE_SERVEUR)
    -- 0,5 m dehors : le serveur accepte (latence), le client bloque (pas de fausse mort).
    assert(R.degatsAutorises(-1, 0.5, false, R.MARGE_SERVEUR))
    assert(not R.degatsAutorises(-1, 0.5, false, R.MARGE_CLIENT))
    -- Tout ce que le client accepte, le serveur l'accepte aussi.
    for d = -10, 10, 0.5 do
        if R.degatsAutorises(-1, d, false, R.MARGE_CLIENT) then
            assert(R.degatsAutorises(-1, d, false, R.MARGE_SERVEUR), 'client plus permissif à ' .. d)
        end
    end
end)

verifier('dehors = intouchable : la marge ne dépasse pas la latence', function()
    -- Un joueur dehors ne peut pas tirer (tir coupé dès la ligne franchie) :
    -- il ne doit pas être tué depuis la zone, même à 2 m du bord.
    assert(R.MARGE_CLIENT == 0, 'le client bloque dès la ligne')
    assert(R.MARGE_SERVEUR <= 1, 'le serveur ne tolère que la latence')
    assert(not R.degatsAutorises(-5, 2, false, R.MARGE_SERVEUR), 'victime à 2 m dehors')
    assert(not R.degatsAutorises(2, -5, false, R.MARGE_SERVEUR), 'tireur à 2 m dehors')
end)

verifier('anti-écrasement : véhicule proche et en mouvement, en redzone et en attaque', function()
    assert(E.couper('redzone', 5, 10) and E.couper('attack', 5, 10))
    assert(not E.couper('lobby', 5, 10), 'lobby non concerné')
    assert(not E.couper('redzone', 5, 0.5), 'véhicule à l arrêt : solide, touchable aux balles')
    assert(not E.couper('redzone', 40, 10), 'véhicule loin : solide, touchable aux balles')
end)

print(('Règles de la redzone : %d test(s) réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
