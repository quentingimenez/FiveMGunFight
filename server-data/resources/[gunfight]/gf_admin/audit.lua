-- =============================================================================
--  gf_admin - JOURNAL D'AUDIT (serveur)
--  Trace les actions d'administration réussies dans gf_admin_log. Aucun
--  identifiant (license, IP, Discord) n'est écrit dans les journaux texte : il
--  ne transite que vers la base, sous forme de paramètres liés. Pendant une
--  panne de base, les lignes attendent en mémoire (file_journal.lua) et partent
--  quand la base revient. Lecture paginée et effacement : sanctions.lua.
-- =============================================================================

GfAudit = {}

-- Dernier refus consigné par (joueur, action) : au plus une ligne par minute.
local DERNIER_REFUS = {}
local DELAI_REFUS_MS = 60000

local RESOURCE = 'gf_admin'
local COLONNES = '(admin_identifier, admin_name, action, target_identifier, target_name, details)'
local MAX_ACTION = 32
local MAX_DETAILS = 255
local TAILLE_FILE = 200
local FILE = FileJournal.nouvelle(TAILLE_FILE)

--- Coupe les détails à MAX_DETAILS caractères, sans casser un caractère UTF-8.
local function tronquer(texte)
    return TexteAdmin.tronquer(texte, MAX_DETAILS)
end

--- Premier identifiant `license:` d'un joueur, ou nil. Les autres préfixes
--- (fivem, ip, discord...) sont ignorés. La native peut renvoyer nil ou
--- autre chose qu'une table : on ne parcourt que les tables.
local function licenseOf(src)
    local ok, ids = pcall(GetPlayerIdentifiers, src)
    if not ok or type(ids) ~= 'table' then return nil end
    for _, id in ipairs(ids) do
        if type(id) == 'string' and id:find('^license:') then return id end
    end
    return nil
end

--- Nom lisible d'un joueur, avec repli si la native ne répond pas.
local function nameOf(src)
    local ok, name = pcall(GetPlayerName, src)
    if ok and name ~= nil then return TexteAdmin.tronquer(tostring(name), 64) end
    return 'joueur ' .. tostring(src)
end

--- Construit l'INSERT : le mot-clé SQL NULL pour les valeurs absentes, un `?`
--- et un paramètre lié seulement pour les valeurs présentes. On évite ainsi
--- les trous nil dans le tableau de paramètres (même procédé que gf_journal).
--- Seuls des noms de colonnes, `?` et `NULL` sont concaténés au SQL.
local function inserer(valeurs)
    local champs, params = {}, {}
    for i = 1, 6 do
        local valeur = valeurs[i]
        if valeur == nil then
            champs[#champs + 1] = 'NULL'
        else
            champs[#champs + 1] = '?'
            params[#params + 1] = valeur
        end
    end
    local requete = ('INSERT INTO gf_admin_log %s VALUES (%s)'):format(
        COLONNES, table.concat(champs, ', '))
    return requete, params
end

--- gf_db doit être démarré ET prêt. Toute erreur (export absent, exception)
--- est absorbée : pas d'écriture, pas d'erreur remontée à l'appelant.
local function pret()
    local ok, ready = pcall(function()
        return GetResourceState('gf_db') == 'started' and exports.gf_db:Pret() == true
    end)
    return ok and ready == true
end

--- Écriture asynchrone. En cas d'échec, la ligne rejoint la file en mémoire.
local function ecrire(valeurs)
    local requete, params = inserer(valeurs)
    pcall(function()
        MySQL.insert(requete, params, function(id)
            if not id then FILE:ajouter(valeurs) end
        end)
    end)
end

--- Trace une action réussie. src 0 = console ; target = id joueur ou nil.
function GfAudit.enregistrer(src, action, target, details)
    -- Validation stricte : refus silencieux, sans print et sans écriture.
    if type(action) ~= 'string' or #action < 1 or #action > MAX_ACTION
        or not action:find('^[a-z_]+$') then
        return
    end

    local adminName, adminIdentifier
    if src == 0 then
        adminName = 'console'
    else
        adminName = nameOf(src)
        adminIdentifier = licenseOf(src)
    end

    -- La cible est un id joueur, éventuellement fourni en chaîne numérique.
    local targetId = tonumber(target)
    local targetName, targetIdentifier
    if targetId and targetId > 0 then
        local ok, name = pcall(GetPlayerName, targetId)
        if ok and name ~= nil then
            targetName = TexteAdmin.tronquer(tostring(name), 64)
            targetIdentifier = licenseOf(targetId)
        end
    end

    local detailTexte
    if details ~= nil then
        local ok, texte = pcall(tostring, details)
        if ok then detailTexte = tronquer(texte) end
    end

    -- Journal texte court : noms et action seulement, jamais d'identifiant.
    local parts = { '[' .. RESOURCE .. ']', adminName, action }
    if targetName then parts[#parts + 1] = targetName end
    if detailTexte then parts[#parts + 1] = detailTexte end
    print(table.concat(parts, ' '))

    local valeurs = { adminIdentifier, adminName, action, targetIdentifier, targetName, detailTexte }
    if pret() then
        ecrire(valeurs)
    else
        local ecartees = FILE:ajouter(valeurs)
        if ecartees > 0 then
            print(('[%s] file du journal pleine : %d ligne(s) ancienne(s) écartée(s)'):format(RESOURCE, ecartees))
        end
    end
end

--- Consigne un refus d'action (S9) : console seulement, sans identifiant, une
--- ligne par minute et par joueur et par action. Rend true si la ligne est écrite.
function GfAudit.refus(src, action, maintenant)
    if type(src) ~= 'number' or src < 1 or type(action) ~= 'string' then return false end
    local cle = src .. ':' .. action
    local dernier = DERNIER_REFUS[cle]
    if dernier and maintenant - dernier < DELAI_REFUS_MS then return false end
    DERNIER_REFUS[cle] = maintenant
    print(('[%s] refus : %s (session %d) : %s'):format(RESOURCE, nameOf(src), src, action))
    return true
end

--- Oublie les refus consignés d'un joueur qui quitte le serveur.
function GfAudit.oublierJoueur(src)
    local prefixe = tostring(src) .. ':'
    for cle in pairs(DERNIER_REFUS) do
        if cle:sub(1, #prefixe) == prefixe then DERNIER_REFUS[cle] = nil end
    end
end

--- Envoie les lignes en attente quand la base est prête.
function GfAudit.viderFile()
    if FILE:taille() == 0 or not pret() then return end
    FILE:vider(function(valeurs)
        ecrire(valeurs)
        return true
    end)
end

--- Efface tout le journal (fondateur) puis laisse une ligne « journal_efface ».
--- Rend true, nombre de lignes effacées ; false, message en cas d'échec.
function GfAudit.effacer(src)
    if not pret() then return false, 'Base indisponible, réessaie dans un instant.' end
    local nomAdmin, identifiantAdmin = 'console', nil
    if src ~= 0 then
        nomAdmin, identifiantAdmin = nameOf(src), licenseOf(src)
    end
    local ok, effacees = pcall(function()
        return MySQL.update.await('DELETE FROM gf_admin_log')
    end)
    if not ok then return false, 'Base indisponible, réessaie dans un instant.' end
    local nombre = tonumber(effacees) or 0
    local trace = { identifiantAdmin, nomAdmin, 'journal_efface', nil, nil, ('%d ligne(s)'):format(nombre) }
    local requete, params = inserer(trace)
    pcall(function() MySQL.insert.await(requete, params) end)
    print(('[%s] %s journal_efface %d ligne(s)'):format(RESOURCE, nomAdmin, nombre))
    return true, nombre
end

--- Page du journal, sans identifiant (ni admin_identifier ni target_identifier).
function GfAudit.lister(page, taille)
    if not pret() then return false, 'Base indisponible, réessaie dans un instant.' end
    local ok, resultat = pcall(function()
        local total = MySQL.scalar.await('SELECT COUNT(*) FROM gf_admin_log')
        local lignes = MySQL.query.await(
            'SELECT id, UNIX_TIMESTAMP(created_at) AS created_ts, admin_name, action, target_name, details FROM gf_admin_log '
            .. 'ORDER BY id DESC LIMIT ? OFFSET ?',
            { taille, (page - 1) * taille })
        return { total = tonumber(total) or 0, lignes = lignes or {} }
    end)
    if not ok then return false, 'Base indisponible, réessaie dans un instant.' end
    return true, resultat
end

-- Relance l'envoi de la file dès que la base revient.
CreateThread(function()
    while true do
        Wait(5000)
        GfAudit.viderFile()
    end
end)

exports('LogAction', GfAudit.enregistrer)
