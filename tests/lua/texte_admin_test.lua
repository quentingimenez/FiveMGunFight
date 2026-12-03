-- =============================================================================
--  Tests du module pur de texte de gf_admin (gf_admin/texte.lua) : troncature par
--  caractères UTF-8 (les colonnes VARCHAR comptent des caractères) et nettoyage.
--  Lancement (depuis la racine du dépôt) : lua tests/lua/texte_admin_test.lua
-- =============================================================================

local function racineDuDepot()
    local surcharge = os.getenv('GF_ROOT')
    if surcharge and surcharge ~= '' then return surcharge end
    local info = debug.getinfo(1, 'S')
    local chemin = info and info.source and info.source:sub(1, 1) == '@' and info.source:sub(2) or ''
    chemin = chemin:gsub('\\', '/')
    if chemin ~= '' and chemin:sub(1, 1) ~= '/' and not chemin:match('^%a:/') then chemin = './' .. chemin end
    local prefixe = chemin:match('^(.*)/tests/lua/texte_admin_test%.lua$')
    if prefixe and prefixe ~= '' then return prefixe end
    return '.'
end

dofile(racineDuDepot() .. '/server-data/resources/[gunfight]/gf_admin/texte.lua')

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

verifier('tronquer : par caractères, jamais au milieu d’un caractère', function()
    local court = TexteAdmin.tronquer('ab' .. string.rep('é', 300), 255)
    egal(true, utf8.len(court) ~= nil, 'UTF-8 valide')
    egal(255, utf8.len(court), 'deux cent cinquante-cinq caractères')
end)

verifier('tronquer : texte déjà court inchangé', function()
    egal('Modo', TexteAdmin.tronquer('Modo', 64), 'inchangé')
end)

verifier('tronquer : séquence UTF-8 invalide, seul l’ASCII reste', function()
    local resultat = TexteAdmin.tronquer('ok\xff\xfe' .. string.rep('a', 10), 5)
    egal('okaaa', resultat, 'octets non ASCII retirés puis coupé à 5')
end)

verifier('nettoyer : contrôles et séparateurs retirés, espaces réduits', function()
    egal('triche x', TexteAdmin.nettoyer('  triche\n\t ; x |', 160), 'texte propre')
end)

verifier('nettoyer : borné en caractères', function()
    egal(160, utf8.len(TexteAdmin.nettoyer(string.rep('é', 300), 160)), 'cent soixante caractères')
end)

print(('%d test(s) réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
