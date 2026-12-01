-- =============================================================================
--  Tests du changement de genre en édition du personnage (gf_lobby, ADR 0007).
--  Lancement : lua5.4 tests/lua/lobby_genre_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
dofile(root .. '/server-data/resources/[gunfight]/gf_lobby/appearance_schema.lua')
local S = GFLobbyAppearanceSchema

local reussis, echecs = 0, 0
local function verifier(nom, fonction)
    local ok, erreur = pcall(fonction)
    if ok then reussis = reussis + 1 else echecs = echecs + 1 print(('ECHEC  %s : %s'):format(nom, tostring(erreur))) end
end

verifier('genreEdite : le genre demandé remplace l actuel', function()
    assert(S.genreEdite('male', 'female') == 'female')
    assert(S.genreEdite('female', 'male') == 'male')
    assert(S.genreEdite('male', 'male') == 'male')
end)

verifier('genreEdite : une demande absente ou invalide garde l actuel', function()
    assert(S.genreEdite('male', nil) == 'male')
    assert(S.genreEdite('female', 'autre') == 'female')
    assert(S.genreEdite('female', 1) == 'female')
end)

verifier('normalize : apparence valide pour le nouveau corps', function()
    local gender = S.genreEdite('male', 'female')
    local appearance = S.normalize(nil, gender, 1234, 0)
    assert(type(appearance) == 'table' and type(appearance.components) == 'table')
end)

print(('lobby_genre_test : %d test(s) réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
