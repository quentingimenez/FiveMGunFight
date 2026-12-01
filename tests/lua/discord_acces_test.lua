-- =============================================================================
--  Tests de gf_discord/acces.lua : décision d'accès au serveur selon le compte
--  Discord (membre du serveur Discord obligatoire), et de l'ordre des sources
--  de photo du lobby (Discord en premier, gf_lobby/cfx.lua).
--  Lancement : lua5.4 tests/lua/discord_acces_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
dofile(root .. '/server-data/resources/[gunfight]/gf_discord/acces.lua')
dofile(root .. '/server-data/resources/[gunfight]/gf_lobby/cfx.lua')
local A = GFDiscordAcces
local C = GFLobbyCfx

local reussis, echecs = 0, 0
local function verifier(nom, fonction)
    local ok, erreur = pcall(fonction)
    if ok then reussis = reussis + 1 else echecs = echecs + 1 print(('ECHEC  %s : %s'):format(nom, tostring(erreur))) end
end

local ID = '123456789012345678'
local GUILDE = '987654321098765432'

verifier('configuration : active seulement avec jeton et serveur valides', function()
    assert(A.actif({ jeton = 'abc', guilde = GUILDE, requis = true }))
    assert(not A.actif({ jeton = '', guilde = GUILDE, requis = true }), 'sans jeton')
    assert(not A.actif({ jeton = 'abc', guilde = 'pasunid', requis = true }), 'serveur invalide')
    assert(not A.actif({ jeton = 'abc', guilde = GUILDE, requis = false }), 'désactivé')
end)

verifier('identifiant Discord : lu dans discord:, refusé sinon', function()
    assert(A.idDiscord({ 'license:abc', 'discord:' .. ID }) == ID)
    assert(A.idDiscord({ 'license:abc' }) == nil)
    assert(A.idDiscord({ 'discord:12ab' }) == nil)
    assert(A.idDiscord(nil) == nil)
end)

verifier('URL : membre du serveur Discord', function()
    assert(A.urlMembre(GUILDE, ID) == 'https://discord.com/api/v10/guilds/' .. GUILDE .. '/members/' .. ID)
end)

verifier('décision : sans Discord lié, refus avec explication', function()
    local d = A.decider({ idDiscord = nil, admin = false, code = nil, invitation = 'https://discord.gg/x' })
    assert(d.accepte == false)
    assert(d.message:find('Discord', 1, true))
end)

verifier('décision : membre (200) accepté', function()
    assert(A.decider({ idDiscord = ID, admin = false, code = 200 }).accepte == true)
end)

verifier('décision : pas membre (404) refusé avec l\'invitation', function()
    local d = A.decider({ idDiscord = ID, admin = false, code = 404, erreurDiscord = 10007, invitation = 'https://discord.gg/x' })
    assert(d.accepte == false)
    assert(d.message:find('https://discord.gg/x', 1, true), 'invitation dans le message')
end)

verifier('décision : 404 « serveur inconnu » (10004) = mauvaise config, accès ouvert', function()
    local d = A.decider({ idDiscord = ID, admin = false, code = 404, erreurDiscord = 10004 })
    assert(d.accepte == true and d.panne == true)
    local m = A.decider({ idDiscord = ID, admin = false, code = 404, erreurDiscord = 10007 })
    assert(m.accepte == false, 'membre inconnu : refus')
end)

verifier('code d\'erreur Discord lu dans la réponse', function()
    assert(A.codeErreur('{"message": "Unknown Member", "code": 10007}') == 10007)
    assert(A.codeErreur('pas du json') == nil)
    assert(A.codeErreur(nil) == nil)
end)

verifier('décision : panne Discord (5xx, 429, délai), accès laissé ouvert', function()
    for _, code in ipairs({ 500, 502, 429, 0, -1 }) do
        local d = A.decider({ idDiscord = ID, admin = false, code = code })
        assert(d.accepte == true and d.panne == true, 'code ' .. code)
    end
end)

verifier('décision : jeton refusé (401/403), accès ouvert et panne signalée', function()
    local d = A.decider({ idDiscord = ID, admin = false, code = 401 })
    assert(d.accepte == true and d.panne == true)
end)

verifier('décision : admin toujours accepté, même sans Discord', function()
    assert(A.decider({ idDiscord = nil, admin = true }).accepte == true)
end)

verifier('photo : Discord en premier quand il est disponible', function()
    assert(C.premiereSource({ 'fivem:1', 'discord:' .. ID }, true) == 'discord')
    assert(C.premiereSource({ 'fivem:1', 'discord:' .. ID }, false) == 'cfx', 'sans jeton')
    assert(C.premiereSource({ 'fivem:1' }, true) == 'cfx', 'sans Discord lié')
end)

print(('%d réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
