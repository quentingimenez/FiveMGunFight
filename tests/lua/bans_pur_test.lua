-- =============================================================================
--  Tests unitaires du module pur des bannissements (gf_core/bans_pur.lua) :
--  durées saisies, raison nettoyée, identifiants retenus (jamais l'IP), validité
--  d'un ban à une date donnée, message affiché à la connexion.
--  Lancement (depuis la racine du dépôt) : lua tests/lua/bans_pur_test.lua
--  Aucune native FiveM n'est appelée.
-- =============================================================================

local function racineDuDepot()
    local surcharge = os.getenv('GF_ROOT')
    if surcharge and surcharge ~= '' then return surcharge end

    local info = debug.getinfo(1, 'S')
    local chemin = info and info.source and info.source:sub(1, 1) == '@' and info.source:sub(2) or ''
    chemin = chemin:gsub('\\', '/')
    if chemin ~= '' and chemin:sub(1, 1) ~= '/' and not chemin:match('^%a:/') then chemin = './' .. chemin end

    local prefixe = chemin:match('^(.*)/tests/lua/bans_pur_test%.lua$')
    if prefixe and prefixe ~= '' then return prefixe end
    return '.'
end

local RACINE = racineDuDepot()
dofile(RACINE .. '/server-data/resources/[gunfight]/gf_core/bans_pur.lua')

-- Bornes de durée comme dans config.lua : 1 minute et 3650 jours.
local MIN_S, MAX_S = 60, 3650 * 86400

local reussis, echecs = 0, 0

local function verifier(nom, fonction)
    local ok, erreur = pcall(fonction)
    if ok then
        reussis = reussis + 1
        print('ok      ' .. nom)
    else
        echecs = echecs + 1
        print('ECHEC   ' .. nom .. '\n        ' .. tostring(erreur))
    end
end

local function egal(attendu, obtenu, message)
    if attendu ~= obtenu then
        error(('%s : attendu %s, obtenu %s'):format(message, tostring(attendu), tostring(obtenu)), 2)
    end
end

verifier('durée : unités m, h, j et d, bornes incluses', function()
    egal(60, BansPur.dureeSecondes('1m', MIN_S, MAX_S), '1m')
    egal(1800, BansPur.dureeSecondes('30m', MIN_S, MAX_S), '30m')
    egal(7200, BansPur.dureeSecondes('2h', MIN_S, MAX_S), '2h')
    egal(604800, BansPur.dureeSecondes('7j', MIN_S, MAX_S), '7j')
    egal(604800, BansPur.dureeSecondes('7d', MIN_S, MAX_S), '7d')
    egal(MAX_S, BansPur.dureeSecondes('3650j', MIN_S, MAX_S), '3650j (maximum)')
end)

verifier('durée : définitif saisi par perm, perma ou definitif (renvoie 0)', function()
    egal(0, BansPur.dureeSecondes('perm', MIN_S, MAX_S), 'perm')
    egal(0, BansPur.dureeSecondes('perma', MIN_S, MAX_S), 'perma')
    egal(0, BansPur.dureeSecondes('definitif', MIN_S, MAX_S), 'definitif')
end)

verifier('durée : valeurs refusées (nil), trop courtes, trop longues ou mal écrites', function()
    for _, saisie in ipairs({ '0m', '45s', '1000000d', '3651j', '999999999999999999999h', 'abc', '', '-5m', '1.5h', '10 m', '2 h' }) do
        egal(nil, BansPur.dureeSecondes(saisie, MIN_S, MAX_S), ('durée %q'):format(saisie))
    end
    egal(nil, BansPur.dureeSecondes(nil, MIN_S, MAX_S), 'durée absente')
    egal(nil, BansPur.dureeSecondes(42, MIN_S, MAX_S), 'durée non textuelle')
end)

verifier('raison : contrôles, séparateurs et espaces retirés, aucune raison par défaut', function()
    egal('triche x', BansPur.raisonPropre('  triche\n\t ; x |'), 'raison nettoyée')
    egal('aucune raison', BansPur.raisonPropre(nil), 'raison absente')
    egal('aucune raison', BansPur.raisonPropre(' ;|` "" '), 'raison faite seulement de séparateurs')
end)

verifier('raison : tronquée à 80 caractères', function()
    local longue = string.rep('a', 200)
    egal(80, #BansPur.raisonPropre(longue), 'longueur après troncature')
end)

verifier('identifiants : seuls license, license2, fivem, discord et steam sont retenus', function()
    local retenus = BansPur.identifiantsBan({
        'license:abc123', 'ip:203.0.113.7', 'fivem:9999', 'steam:110000100000001',
        'discord:4242', 'license2:xyz789', 'xbl:111', 'live:222',
    })
    egal(5, #retenus, 'nombre d’identifiants retenus')
    local types = {}
    for _, entree in ipairs(retenus) do
        types[#types + 1] = entree.type
        egal(false, entree.type == 'ip', 'une IP ne doit jamais être retenue')
    end
    table.sort(types)
    egal('discord,fivem,license,license2,steam', table.concat(types, ','), 'types retenus')
end)

verifier('identifiants : doublons supprimés, valeurs vides ou mal formées écartées', function()
    local retenus = BansPur.identifiantsBan({
        'license:abc', 'license:abc', 'steam:', 'fivem:ab cd', 'fivem:' .. string.rep('9', 70),
        42, '', 'discord:55',
    })
    egal(2, #retenus, 'licence dédoublonnée + discord seul')
    egal('license', retenus[1].type, 'premier type')
    egal('abc', retenus[1].valeur, 'valeur de la licence')
    egal('discord', retenus[2].type, 'second type')
end)

verifier('identifiants : liste vide ou absente donne une liste vide', function()
    egal(0, #BansPur.identifiantsBan({}), 'liste vide')
    egal(0, #BansPur.identifiantsBan(nil), 'liste absente')
end)

verifier('validité : définitif, en cours, expiré et levé', function()
    local maintenant = 1000
    egal(true, BansPur.estActif({ expire_ts = nil, levee_ts = nil }, maintenant), 'définitif')
    egal(true, BansPur.estActif({ expire_ts = 1010, levee_ts = nil }, maintenant), 'en cours')
    egal(false, BansPur.estActif({ expire_ts = 1000, levee_ts = nil }, maintenant), 'expire à l’instant')
    egal(false, BansPur.estActif({ expire_ts = 999, levee_ts = nil }, maintenant), 'expiré')
    egal(false, BansPur.estActif({ expire_ts = nil, levee_ts = 995 }, maintenant), 'levé')
    egal(false, BansPur.estActif(nil, maintenant), 'absent')
end)

verifier('message : raison et fin visibles, texte court', function()
    local message = BansPur.messageConnexion('triche', 'définitive')
    egal(true, message:find('triche', 1, true) ~= nil, 'la raison est affichée')
    egal(true, message:find('définitive', 1, true) ~= nil, 'la fin est affichée')
    egal(true, #message <= 200, 'message court')
end)

verifier('raison : coupée à 80 caractères, sans casser un caractère UTF-8', function()
    local raison = BansPur.raisonPropre('a' .. string.rep('é', 100))
    egal(true, utf8.len(raison) ~= nil, 'UTF-8 valide après troncature')
    egal(80, utf8.len(raison), 'quatre-vingts caractères')
end)

verifier('identifiants : un seul identifiant par type (pas de colonne en double)', function()
    local retenus = BansPur.identifiantsBan({ 'license:AAA', 'license:BBB' })
    egal(1, #retenus, 'une seule licence retenue')
    egal('AAA', retenus[1].valeur, 'la première est retenue')
end)

print(('%d test(s) réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
