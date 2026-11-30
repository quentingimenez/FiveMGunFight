-- =============================================================================
--  Tests de gf_lobby/cfx.lua : identifiant Cfx.re, requête au forum, lecture
--  des cartes de profil (photo, pseudo, inscription, titre) et refus des
--  valeurs douteuses.
--  Lancement : lua5.4 tests/lua/lobby_cfx_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
dofile(root .. '/server-data/resources/[gunfight]/gf_lobby/cfx.lua')
local C = GFLobbyCfx

local reussis, echecs = 0, 0
local function verifier(nom, fonction)
    local ok, erreur = pcall(fonction)
    if ok then reussis = reussis + 1 else echecs = echecs + 1 print(('ECHEC  %s : %s'):format(nom, tostring(erreur))) end
end

verifier('identifiant : lu dans fivem:, absent sinon', function()
    assert(C.idCfx({ 'license:abc', 'fivem:123456', 'discord:1' }) == 123456)
    assert(C.idCfx({ 'license:abc', 'steam:11' }) == nil)
    assert(C.idCfx({ 'fivem:abc' }) == nil and C.idCfx(nil) == nil)
end)

verifier('requête : une URL du forum, ids uniques, limite par lot', function()
    assert(C.urlCartes({ 12, 7, 12 }) == C.FORUM .. '/user-cards.json?user_ids=12,7')
    assert(C.urlCartes({}) == nil)
    local beaucoup = {}
    for i = 1, C.MAX_PAR_REQUETE + 10 do beaucoup[i] = i end
    local url = C.urlCartes(beaucoup)
    local n = select(2, url:gsub(',', ',')) + 1
    assert(n == C.MAX_PAR_REQUETE, 'lot limité : ' .. n)
end)

verifier('photo : modèle du forum mis à la taille, sinon refusée', function()
    assert(C.avatarUrl('/user_avatar/forum.cfx.re/root/{size}/1292_2.png')
        == 'https://forum.cfx.re/user_avatar/forum.cfx.re/root/' .. C.TAILLE .. '/1292_2.png')
    assert(C.avatarUrl('/letter_avatar_proxy/v4/letter/j/8edcca/{size}.png')
        == 'https://forum.cfx.re/letter_avatar_proxy/v4/letter/j/8edcca/' .. C.TAILLE .. '.png')
    assert(C.avatarUrl('https://exemple.com/x.png') == nil, 'autre site refusé')
    assert(C.avatarUrl('/user_avatar/../../x"onerror.png') == nil, 'caractères refusés')
    assert(C.avatarUrl(nil) == nil)
end)

verifier('cartes : profil complet par identifiant', function()
    local cartes = C.lireCartes({ users = {
        { id = 1, username = 'root', avatar_template = '/user_avatar/forum.cfx.re/root/{size}/1292_2.png',
          created_at = '2016-12-21T15:45:57.054Z', title = 'Fondateur' },
        { id = 2, username = 'pas bien<script>', avatar_template = '/user_avatar/x/{size}/1.png' },
        { id = 'x', username = 'sansid' },
    } })
    local p = assert(cartes[1], 'profil 1')
    assert(p.pseudo == 'root' and p.depuis == '2016-12-21' and p.titre == 'Fondateur')
    assert(p.avatar:find('^https://forum%.cfx%.re/user_avatar/'))
    assert(cartes[2] and cartes[2].pseudo == nil, 'pseudo douteux retiré, photo gardée')
    assert(cartes[2].avatar ~= nil)
    local n = 0
    for _ in pairs(cartes) do n = n + 1 end
    assert(n == 2, 'carte sans identifiant ignorée')
    assert(next(C.lireCartes(nil)) == nil and next(C.lireCartes({ users = 'x' })) == nil)
end)

print(('Profil Cfx.re : %d test(s) réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
