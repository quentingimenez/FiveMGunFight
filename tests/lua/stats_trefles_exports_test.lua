-- =============================================================================
--  gf_stats - trèfles : exports DepenserTrefles et GagnerTrefles (pass de
--  combat, consommé par gf_pass). Le vrai trefles.lua est exécuté dans le bac
--  à sable tests/lua/lib/fivem.lua : oxmysql et gf_core sont des faux qui
--  capturent les requêtes et notifications, GFEconomie et GFStats des factices
--  (montantOffret reflète le contrat [1, DON_MAX] de economie.lua ; la borne
--  vit ici pour le sabotage V3). Aucune autre règle du fichier n'est recopiée.
--  Lancement (racine du dépôt) : lua5.4 tests/lua/stats_trefles_exports_test.lua
-- =============================================================================

local RACINE = os.getenv('GF_ROOT') or '.'
package.path = RACINE .. '/tests/lua/lib/?.lua;' .. package.path

local F = require('fivem')
local T = require('assert')

local RESSOURCE = 'server-data/resources/[gunfight]/gf_stats/'

-- Borne de GFEconomie.montantOffert (economie.lua : DON_MAX = 1000000).
-- Sabotage V3 : relâcher cette borne à 10 000 000 doit rougir les cas
-- « montant > 1 000 000 » ci-dessous.
local DON_MAX = 1000000

-- Joueur 5 : connecté (nom connu) mais sans identifiant ; 99 : jamais connecté.
local NOMS = { [1] = 'Alice', [2] = 'Bob', [3] = 'Carole', [4] = 'David', [5] = 'SansId' }

local function identifierFaux(src)
    if src == 5 or NOMS[src] == nil then return nil end
    return 'license:faux' .. tostring(src)
end

-- Bac à sable : base factice (verdicts un par requête, 'PANNE' = échec oxmysql),
-- notifications et prints captés, événements réseau dans sb.sent.
local function serveur()
    local requetes = {}
    local verdicts = {}
    local notifications = {}
    local prints = {}
    local commandes = {}

    local oxmysql = {}
    for _, methode in ipairs({ 'scalar', 'update', 'execute', 'insert' }) do
        oxmysql[methode] = function(_, sql, params, suite)
            requetes[#requetes + 1] = { methode = methode, sql = sql, params = params }
            local verdict = table.remove(verdicts, 1)
            if verdict == nil then error('requête SQL imprévue : ' .. methode) end
            if verdict == 'PANNE' then
                return suite(nil)
            end
            suite(verdict)
        end
    end

    local GFEconomie = {
        REPRISE_MAX = 300,
        GAINS = { redzone_kill = 10 },
        etat = function(secondes) return { mult = 1, secondes = secondes } end,
        reprise = function() return 0 end,
        gain = function(base) return base end,
    }
    function GFEconomie.montantOffert(valeur)
        local montant = tonumber(valeur)
        if not montant or montant ~= montant then return nil end
        montant = math.floor(montant)
        if montant < 1 or montant > DON_MAX then return nil end
        return montant
    end

    local sb = F.sandbox({
        resource = 'gf_stats',
        globals = {
            GFStats = { identifierOf = identifierFaux, estAppelable = function(v) return type(v) == 'function' end },
            GFEconomie = GFEconomie,
            GetPlayerName = function(id) return NOMS[id] end,
            GetPlayers = function() return { '1', '2', '3', '4', '5' } end,
            GetResourceState = function() return 'missing' end,
            RegisterCommand = function(nom, fn) commandes[nom] = fn end,
            print = function(...)
                local parties = {}
                for i = 1, select('#', ...) do parties[i] = tostring((select(i, ...))) end
                prints[#prints + 1] = table.concat(parties, ' ')
            end,
        },
        exports = {
            oxmysql = oxmysql,
            gf_core = {
                Notify = function(_, src, texte, options)
                    notifications[#notifications + 1] = { src = src, texte = texte, options = options }
                end,
                IsAdmin = function() return false end,
                GetWeaponCatalog = function() return {} end,
                GetStarterWeapons = function() return {} end,
            },
        },
    })
    sb:load(RESSOURCE .. 'trefles.lua')

    sb.requetes = requetes
    sb.verdicts = verdicts
    sb.notifications = notifications
    sb.prints = prints
    sb.commandes = commandes
    return sb
end

-- Événements réseau envoyés sous ce nom (TriggerClientEvent).
local function evenements(sb, nom)
    local liste = {}
    for _, envoi in ipairs(sb.sent) do
        if envoi.nom == nom then liste[#liste + 1] = envoi end
    end
    return liste
end

-- Lance un handler serveur comme si `src` en était la source.
local function depuis(sb, src, nom, ...)
    sb.env.source = src
    local handlers = sb.events[nom]
    assert(handlers and handlers[1], 'handler absent : ' .. nom)
    handlers[1](...)
end

-- Demande d'état économie du joueur `src` (anti-spam : 400 ms).
local function demanderEtat(sb, src)
    sb:advance(500)
    depuis(sb, src, 'gf_stats:economy')
end

-- Invoque l'export avec une suite qui capture la réponse. La suite est
-- ajoutée à la fin des arguments via table.unpack : `fn(..., suite)` ne
-- convient pas car un `...` hors dernière position est ajusté à une seule
-- valeur par Lua.
local function invoquer(fn, ...)
    local reponse = { appelle = false, n = 0, args = {} }
    local n = select('#', ...)
    local args = { ... }
    args[n + 1] = function(...)
        reponse.appelle = true
        reponse.n = select('#', ...)
        for i = 1, reponse.n do reponse.args[i] = select(i, ...) end
    end
    fn(table.unpack(args, 1, n + 1))
    return reponse
end

-- Vrai si l'export existe ; sinon compte un échec (passage rouge attendu
-- avant l'implémentation) et le cas est sauté.
local function exportPresent(sb, nom)
    if type(sb.provided[nom]) == 'function' then return true end
    T.check(false, "export " .. nom .. " enregistré")
    return false
end

-- Un fragment exact (find sans motifs) doit apparaître dans le SQL.
local function contientSQL(sb, i, fragment, message)
    local requete = sb.requetes[i]
    T.check(requete ~= nil and requete.sql:find(fragment, 1, true) ~= nil, message)
end

-- ---------------------------------------------------------------- enregistrements
do
    local sb = serveur()
    for _, nom in ipairs({ 'playerJoining', 'playerDropped', 'gf:modeKill', 'gf:matchEnded',
        'gf_stats:economy', 'gf_stats:crates', 'gf_stats:openCrate' }) do
        T.check(sb.events[nom] ~= nil and sb.events[nom][1] ~= nil, 'handler présent : ' .. nom)
    end
    T.check(type(sb.commandes.trefles) == 'function', "commande trefles enregistrée")
    T.check(type(sb.provided.OffrirTrefles) == 'function', 'export OffrirTrefles conservé')
end

-- ---------------------------------------------------------------- comportements existants
-- crediter (gf:modeKill) : crédit upsert avec earned, notification avec mult.
do
    local sb = serveur()
    sb.verdicts[1] = 1   -- upsert
    sb.verdicts[2] = 42  -- solde relu
    depuis(sb, 1, 'gf:modeKill', { killer = 1, mode = 'redzone' })
    T.equal(#sb.requetes, 2, 'crediter : upsert puis relecture du solde')
    T.equal(sb.requetes[1].methode, 'execute', 'crediter : upsert en execute')
    contientSQL(sb, 1, 'INSERT INTO gf_trefles (identifier, balance, earned) VALUES (?, ?, ?)',
        'crediter : insertion upsert exacte')
    contientSQL(sb, 1, 'ON DUPLICATE KEY UPDATE balance = balance + VALUES(balance), earned = earned + VALUES(earned)',
        'crediter : earned suivi à la hausse')
    T.deepEqual(sb.requetes[1].params, { 'license:faux1', 10, 10 }, 'crediter : base × mult')
    T.equal(#sb.notifications, 1, 'crediter : une notification')
    T.equal(sb.notifications[1].texte, '+10 trèfles · élimination', 'crediter : texte exact')
    T.deepEqual(sb.notifications[1].options, {
        title = 'Trèfles', level = 'success', clovers = 10, mult = 1, reason = 'élimination',
    }, 'crediter : options complètes')
    local etat = evenements(sb, 'gf_stats:hub')
    T.equal(#etat, 1, 'crediter : état envoyé une fois')
    T.equal(etat[1] and etat[1].args[2] and etat[1].args[2].balance, 42, 'crediter : solde relayé')
end

-- OffrirTrefles : même requête et même notification qu'avant le lot.
do
    local sb = serveur()
    sb.verdicts[1] = 1
    sb.verdicts[2] = 25
    local credites
    sb.provided.OffrirTrefles({ 2 }, 25, function(n) credites = n end)
    T.equal(credites, 1, 'offrir : un joueur crédité')
    T.equal(#sb.requetes, 2, 'offrir : upsert puis relecture')
    contientSQL(sb, 1, 'INSERT INTO gf_trefles (identifier, balance) VALUES (?, ?)', 'offrir : insertion exacte')
    T.deepEqual(sb.requetes[1].params, { 'license:faux2', 25 }, 'offrir : paramètres exacts')
    T.equal(#sb.notifications, 1, 'offrir : joueur prévenu')
    T.equal(sb.notifications[1].texte, '+25 trèfles offerts par un administrateur.', 'offrir : texte exact')
end

-- Commande console « trefles <id> <montant> » : compte rendu inchangé.
do
    local sb = serveur()
    sb.verdicts[1] = 1
    sb.verdicts[2] = 7
    sb.commandes.trefles(0, { '3', '7' })
    T.equal(#sb.requetes, 2, 'commande trefles : écriture puis relecture')
    T.equal(#sb.prints, 1, 'commande trefles : une ligne en console')
    T.equal(sb.prints[1], '[gf_stats] 7 trèfles ajoutés à Carole.', 'commande trefles : compte rendu exact')
    T.equal(#sb.notifications, 1, 'commande trefles : cible prévenue')
end

-- ---------------------------------------------------------------- DepenserTrefles
-- Débit réussi : le cache du solde est invalidé puis relu à la nouvelle valeur.
do
    local sb = serveur()
    if exportPresent(sb, 'DepenserTrefles') then
        sb.verdicts[1] = 1000 -- préchauffe du cache de solde
        demanderEtat(sb, 1)
        sb.verdicts[1] = 1    -- UPDATE touche une ligne
        sb.verdicts[2] = 900  -- nouveau solde relu
        local r = invoquer(sb.provided.DepenserTrefles, 1, 100, 'pass de combat : palier 3')
        T.check(r.appelle, 'dépense : suite appelée')
        T.equal(r.n, 2, 'dépense : suite(true, solde) à deux arguments')
        T.equal(r.args[1], true, 'dépense : succès')
        T.equal(r.args[2], 900, 'dépense : nouveau solde rendu')
        T.equal(#sb.requetes, 3, 'dépense : lecture initiale, UPDATE, relecture')
        local maj = sb.requetes[2]
        T.equal(maj.methode, 'update', 'dépense : débit en update')
        contientSQL(sb, 2, 'UPDATE gf_trefles SET balance = balance - ?, spent = spent + ?',
            'dépense : débit du solde et du compteur spent')
        contientSQL(sb, 2, 'WHERE identifier = ? AND balance >= ?',
            'dépense : garde atomique balance >= ?')
        T.deepEqual(maj.params, { 100, 100, 'license:faux1', 100 }, 'dépense : paramètres exacts')
        T.equal(sb.requetes[3].methode, 'scalar', 'dépense : relecture du solde après débit')
        T.equal(#sb.notifications, 1, 'dépense : une notification')
        T.equal(sb.notifications[1].texte, '-100 trèfles · pass de combat : palier 3', 'dépense : texte exact')
        T.deepEqual(sb.notifications[1].options, {
            title = 'Trèfles', level = 'success', reason = 'pass de combat : palier 3',
        }, 'dépense : sans champ clovers')
        local etats = evenements(sb, 'gf_stats:hub')
        T.equal(#etats, 2, 'dépense : état avant et après')
        T.equal(etats[2] and etats[2].args[2] and etats[2].args[2].balance, 900,
            'dépense : cache de solde invalidé puis relu à 900')
        T.equal(#sb.prints, 0, 'dépense : aucun journal au succès')
    end
end

-- Débit refusé : le solde n'a pas bougé, mais l'état est quand même renvoyé.
do
    local sb = serveur()
    if exportPresent(sb, 'DepenserTrefles') then
        sb.verdicts[1] = 0  -- UPDATE touche zéro ligne
        sb.verdicts[2] = 50 -- solde relu pour l'état
        local r = invoquer(sb.provided.DepenserTrefles, 1, 100, 'caisse')
        T.check(r.appelle, 'dépense refusée : suite appelée')
        T.equal(r.n, 2, 'dépense refusée : suite(false, nil)')
        T.equal(r.args[1], false, 'dépense refusée : échec rendu')
        T.equal(r.args[2], nil, 'dépense refusée : aucun solde rendu')
        T.equal(#sb.requetes, 2, 'dépense refusée : UPDATE puis relecture de l état')
        contientSQL(sb, 1, 'WHERE identifier = ? AND balance >= ?', 'dépense refusée : garde atomique présente')
        T.equal(#sb.notifications, 0, 'dépense refusée : aucune notification')
        T.equal(#sb.prints, 1, 'dépense refusée : un journal')
        T.equal(sb.prints[1], '[gf_stats] dépense refusée : solde insuffisant (Alice #1)',
            'dépense refusée : journal exact, sans identifiant')
        local etat = evenements(sb, 'gf_stats:hub')[1]
        T.equal(etat and etat.args[2] and etat.args[2].balance, 50, 'dépense refusée : solde relu dans l état')
    end
end

-- Montants invalides : refus avant toute requête SQL.
do
    local sb = serveur()
    if exportPresent(sb, 'DepenserTrefles') then
        for _, mauvais in ipairs({ 0, -5, 'abc', true, 1000001, 2000000 }) do
            local r = invoquer(sb.provided.DepenserTrefles, 1, mauvais, 'raison')
            T.check(r.appelle and r.args[1] == false and r.args[2] == nil and r.n == 2,
                ('dépense montant invalide (%s) : suite(false, nil)'):format(tostring(mauvais)))
            T.equal(#sb.requetes, 0, ('dépense montant invalide (%s) : aucune requête'):format(tostring(mauvais)))
            T.equal(#sb.notifications, 0, ('dépense montant invalide (%s) : aucune notification'):format(tostring(mauvais)))
            T.equal(sb.prints[#sb.prints], '[gf_stats] dépense refusée : montant invalide (Alice #1)',
                ('dépense montant invalide (%s) : journal exact'):format(tostring(mauvais)))
        end
    end
end

-- Cible absente ou sans identifiant : refus avant toute requête, journal sans license.
do
    local sb = serveur()
    if exportPresent(sb, 'DepenserTrefles') then
        for _, cible in ipairs({ 99, 'abc', 1.5 }) do
            local r = invoquer(sb.provided.DepenserTrefles, cible, 100, 'raison')
            T.check(r.appelle and r.args[1] == false and r.args[2] == nil,
                ('dépense cible %s : suite(false, nil)'):format(tostring(cible)))
            T.equal(#sb.requetes, 0, ('dépense cible %s : aucune requête'):format(tostring(cible)))
        end
        T.equal(sb.prints[1], '[gf_stats] dépense refusée : joueur absent (99 #99)', 'dépense cible 99 : journal exact')
        T.equal(sb.prints[2], '[gf_stats] dépense refusée : joueur absent (nil #nil)', 'dépense cible abc : journal exact')
        T.equal(sb.prints[3], '[gf_stats] dépense refusée : joueur absent (1.5 #1.5)', 'dépense cible 1.5 : journal exact')
        local r = invoquer(sb.provided.DepenserTrefles, 5, 100, 'raison')
        T.check(r.appelle and r.args[1] == false, 'dépense sans identifiant : suite(false, nil)')
        T.equal(#sb.requetes, 0, 'dépense sans identifiant : aucune requête')
        T.equal(sb.prints[4], '[gf_stats] dépense refusée : joueur absent (SansId #5)',
            'dépense sans identifiant : journal exact')
    end
end

-- Panne oxmysql : suite(false, nil), pas de notification ni de journal de refus.
do
    local sb = serveur()
    if exportPresent(sb, 'DepenserTrefles') then
        sb.verdicts[1] = 'PANNE'
        local r = invoquer(sb.provided.DepenserTrefles, 1, 100, 'raison')
        T.check(r.appelle and r.args[1] == false and r.args[2] == nil, 'dépense panne SQL : suite(false, nil)')
        T.equal(#sb.requetes, 1, 'dépense panne SQL : la seule tentative de débit')
        T.equal(#sb.notifications, 0, 'dépense panne SQL : aucune notification')
        T.equal(#sb.prints, 0, 'dépense panne SQL : aucun journal de refus')
        T.equal(#evenements(sb, 'gf_stats:hub'), 0, 'dépense panne SQL : aucun état renvoyé')
    end
end

-- Raison : défaut « dépense », puis tronquée à 64 caractères.
do
    local sb = serveur()
    if exportPresent(sb, 'DepenserTrefles') then
        sb.verdicts[1] = 1
        sb.verdicts[2] = 400
        local r = invoquer(sb.provided.DepenserTrefles, 1, 50, nil)
        T.check(r.appelle and r.args[1] == true, 'dépense sans raison : succès')
        T.equal(sb.notifications[1].texte, '-50 trèfles · dépense', 'dépense sans raison : défaut « dépense »')
        T.equal(sb.notifications[1].options.reason, 'dépense', 'dépense sans raison : reason par défaut')
        sb.verdicts[1] = 1
        sb.verdicts[2] = 350
        r = invoquer(sb.provided.DepenserTrefles, 1, 50, string.rep('r', 100))
        T.check(r.appelle and r.args[1] == true, 'dépense raison longue : succès')
        T.equal(sb.notifications[2].texte, '-50 trèfles · ' .. string.rep('r', 64),
            'dépense raison longue : tronquée à 64')
    end
end

-- Suite absente : la dépense fonctionne quand même, sans erreur.
do
    local sb = serveur()
    if exportPresent(sb, 'DepenserTrefles') then
        sb.verdicts[1] = 1
        sb.verdicts[2] = 400
        local ok, err = pcall(function() sb.provided.DepenserTrefles(1, 50, 'test') end)
        T.check(ok, ('dépense sans suite : aucune erreur (%s)'):format(tostring(err)))
        T.equal(#sb.requetes, 2, 'dépense sans suite : débit et relecture effectués')
        T.equal(#sb.notifications, 1, 'dépense sans suite : joueur prévenu')
    end
end

-- ---------------------------------------------------------------- GagnerTrefles
-- Gain réussi : upsert avec earned, notification avec clovers, cache invalidé.
do
    local sb = serveur()
    if exportPresent(sb, 'GagnerTrefles') then
        sb.verdicts[1] = 50  -- préchauffe du cache de solde
        demanderEtat(sb, 2)
        sb.verdicts[1] = 1   -- upsert
        sb.verdicts[2] = 150 -- solde relu
        local r = invoquer(sb.provided.GagnerTrefles, 2, 100, 'palier 1 atteint')
        T.check(r.appelle, 'gain : suite appelée')
        T.equal(r.n, 1, 'gain : suite(true) à un argument')
        T.equal(r.args[1], true, 'gain : succès')
        T.equal(#sb.requetes, 3, 'gain : lecture initiale, upsert, relecture')
        local upsert = sb.requetes[2]
        T.equal(upsert.methode, 'execute', 'gain : crédit en execute')
        contientSQL(sb, 2, 'INSERT INTO gf_trefles (identifier, balance, earned) VALUES (?, ?, ?)',
            'gain : insertion upsert exacte')
        contientSQL(sb, 2, 'ON DUPLICATE KEY UPDATE balance = balance + VALUES(balance), earned = earned + VALUES(earned)',
            'gain : le crédit compte dans earned')
        T.deepEqual(upsert.params, { 'license:faux2', 100, 100 }, 'gain : paramètres exacts')
        T.equal(#sb.notifications, 1, 'gain : une notification')
        T.equal(sb.notifications[1].texte, '+100 trèfles · palier 1 atteint', 'gain : texte exact')
        T.deepEqual(sb.notifications[1].options, {
            title = 'Trèfles', level = 'success', clovers = 100, reason = 'palier 1 atteint',
        }, 'gain : options complètes avec clovers')
        local etats = evenements(sb, 'gf_stats:hub')
        T.equal(#etats, 2, 'gain : état avant et après')
        T.equal(etats[2] and etats[2].args[2] and etats[2].args[2].balance, 150,
            'gain : cache de solde invalidé puis relu à 150')
        T.equal(#sb.prints, 0, 'gain : aucun journal au succès')
    end
end

-- Montants invalides : refus avant toute requête SQL.
do
    local sb = serveur()
    if exportPresent(sb, 'GagnerTrefles') then
        for _, mauvais in ipairs({ 0, -1, 'abc', true, 1000001 }) do
            local r = invoquer(sb.provided.GagnerTrefles, 2, mauvais, 'raison')
            T.check(r.appelle and r.args[1] == false and r.n == 1,
                ('gain montant invalide (%s) : suite(false)'):format(tostring(mauvais)))
            T.equal(#sb.requetes, 0, ('gain montant invalide (%s) : aucune requête'):format(tostring(mauvais)))
            T.equal(#sb.notifications, 0, ('gain montant invalide (%s) : aucune notification'):format(tostring(mauvais)))
            T.equal(sb.prints[#sb.prints], '[gf_stats] gain refusé : montant invalide (Bob #2)',
                ('gain montant invalide (%s) : journal exact'):format(tostring(mauvais)))
        end
    end
end

-- Joueur absent ou sans identifiant : refus avant toute requête, journal sans license.
do
    local sb = serveur()
    if exportPresent(sb, 'GagnerTrefles') then
        local r = invoquer(sb.provided.GagnerTrefles, 99, 100, 'raison')
        T.check(r.appelle and r.args[1] == false and r.n == 1, 'gain joueur absent : suite(false)')
        T.equal(#sb.requetes, 0, 'gain joueur absent : aucune requête')
        T.equal(#sb.prints, 1, 'gain joueur absent : un journal')
        T.equal(sb.prints[1], '[gf_stats] gain refusé : joueur absent (99 #99)', 'gain joueur absent : journal exact')
        r = invoquer(sb.provided.GagnerTrefles, 5, 100, 'raison')
        T.check(r.appelle and r.args[1] == false, 'gain sans identifiant : suite(false)')
        T.equal(#sb.requetes, 0, 'gain sans identifiant : aucune requête')
        T.equal(sb.prints[2], '[gf_stats] gain refusé : joueur absent (SansId #5)',
            'gain sans identifiant : journal exact')
    end
end

-- Panne oxmysql : suite(false), pas de notification ni de journal de refus.
do
    local sb = serveur()
    if exportPresent(sb, 'GagnerTrefles') then
        sb.verdicts[1] = 'PANNE'
        local r = invoquer(sb.provided.GagnerTrefles, 2, 100, 'raison')
        T.check(r.appelle and r.args[1] == false and r.n == 1, 'gain panne SQL : suite(false)')
        T.equal(#sb.requetes, 1, 'gain panne SQL : la seule tentative de crédit')
        T.equal(#sb.notifications, 0, 'gain panne SQL : aucune notification')
        T.equal(#sb.prints, 0, 'gain panne SQL : aucun journal de refus')
        T.equal(#evenements(sb, 'gf_stats:hub'), 0, 'gain panne SQL : aucun état renvoyé')
    end
end

-- Raison : défaut « gain », puis tronquée à 64 caractères.
do
    local sb = serveur()
    if exportPresent(sb, 'GagnerTrefles') then
        sb.verdicts[1] = 1
        sb.verdicts[2] = 80
        local r = invoquer(sb.provided.GagnerTrefles, 2, 30, nil)
        T.check(r.appelle and r.args[1] == true, 'gain sans raison : succès')
        T.equal(sb.notifications[1].texte, '+30 trèfles · gain', 'gain sans raison : défaut « gain »')
        T.equal(sb.notifications[1].options.reason, 'gain', 'gain sans raison : reason par défaut')
        sb.verdicts[1] = 1
        sb.verdicts[2] = 80
        r = invoquer(sb.provided.GagnerTrefles, 2, 30, string.rep('g', 100))
        T.check(r.appelle and r.args[1] == true, 'gain raison longue : succès')
        T.equal(sb.notifications[2].texte, '+30 trèfles · ' .. string.rep('g', 64),
            'gain raison longue : tronquée à 64')
    end
end

T.finish('trèfles exports pass de combat')
