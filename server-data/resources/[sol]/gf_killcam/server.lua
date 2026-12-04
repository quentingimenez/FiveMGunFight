-- =============================================================================
--  gf_killcam - SERVEUR
--  Un ticket par kill : le tueur envoie son clip par morceaux, le serveur le
--  relaie à la victime, puis le range en RAM pour les admins. Abandon si le clip
--  n'arrive pas à temps ou si un morceau est refusé. Aucun identifiant (licence,
--  IP, ...) n'est lu, gardé ni envoyé. Aucun clip n'est écrit sur disque ni en base.
-- =============================================================================

-- Heure serveur (UTC) estimée : base + GetGameTimer(). Fixée une fois au
-- chargement pour ne pas suivre les changements de l'horloge système.
local base = os.time() * 1000 - GetGameTimer()

-- Tickets ouverts : ticket -> { victime, tueur, durationMs, meta, assemblage,
-- total, chars, recus, victimeAbsente }.
local Tickets = {}
-- Compteur des tickets : garantit l'unicité même si math.random se répète.
local compteurTicket = 0
-- Fin de l'attente de réapparition par victime (horloge serveur).
local Restants = {}
-- Dernière réponse d'heure par joueur, pour le rate-limit.
local DerniereHeure = {}
local HEURE_INTERVALLE = 5000
-- Dernière demande de liste admin par joueur : une par seconde au plus.
local DerniereListe = {}
local LISTE_INTERVALLE = 1000
-- Envoi admin en cours, par admin : un seul à la fois.
local EnvoiAdmin = {}
-- Clip complet que la victime peut regarder : victime -> { id, debut }. debut (horloge
-- serveur) est posé au premier viewing(true) accepté ; nil tant que la lecture n'a pas commencé.
local Vues = {}
-- Dernier viewing(true) accepté, par joueur (rate-limit).
local DerniereVue = {}
-- Joueurs qui ont coupé la killcam dans leurs Paramètres (gf_killcam:preference) :
-- joueur -> true. Absent : killcam active. Effacé au départ du joueur.
local SansKillcam = {}

-- Visionnage : chaque viewing(true) repousse la fin de l'attente de 2,5 s, sans dépasser
-- MaxWatchMs depuis le premier message ; un message true par 400 ms et par joueur. Après
-- le transfert du dernier morceau, la lecture a 5 s pour démarrer.
local FENETRE_VUE_MS = 2500
local VUE_INTERVALLE = 400
local DEMARRAGE_LECTURE_MS = 5000

local PREFIXE_WEBM = 'GkXf'
local IDENTIFIANT_MAX = 48

-- Stock des clips pour les admins (RAM uniquement). Nil si la configuration est
-- invalide : aucun clip n'est alors gardé.
local Store = GFKillcamStore.nouveau({
    keepMs = Config.Video.KeepMs,
    maxClips = Config.Video.MaxClips,
    maxChars = Config.Video.MaxStoreChars,
})

-- ---------------------------------------------------------------- Utilitaires

-- Entier au sens strict : un nombre dont la valeur est entière, jamais une chaîne.
local function entier(valeur)
    if type(valeur) ~= 'number' then return nil end
    return math.tointeger(valeur)
end

-- Identifiant de ticket ou de clip : caractères [%w%-], 48 au plus.
local function identifiantValide(valeur)
    return type(valeur) == 'string' and #valeur >= 1 and #valeur <= IDENTIFIANT_MAX
        and valeur:find('^[%w%-]+$') ~= nil
end

-- Joueur connecté : identifiant entier de 1 au moins, présent sur le serveur.
local function joueurConnecte(src)
    local id = entier(src)
    return id ~= nil and id >= 1 and GetPlayerName(src) ~= nil
end

-- Vrai si le joueur a le droit de voir la liste. Sous pcall : une ressource gf_core indisponible
-- ne doit jamais interrompre le handler.
local function estAdmin(src)
    local ok, admin = pcall(function() return exports.gf_core:Peut(src, 'killcams') end)
    return ok and admin == true
end

-- Ticket court et unique, jamais réutilisé tant qu'il est ouvert.
local function nouveauTicket()
    local ticket
    repeat
        compteurTicket = compteurTicket + 1
        ticket = ('k%d-%x'):format(compteurTicket, math.random(0, 0xffffff))
    until Tickets[ticket] == nil
    return ticket
end

-- Débit d'envoi demandé au tueur, d'après la limite d'envoi latent de FXServer : la convar
-- est relue à chaque kill (150 si elle est absente ou farfelue), et le débit reste sous
-- Config.Video.UploadBps (debit.lua).
local function debitEnvoi()
    local limite = tonumber(GetConvar('rateLimiter_latentEventFlood_rate', '150'))
    return GFKillcamDebit.sur(limite, Config.Video.UploadBps)
end

-- Abandon d'un ticket : il est retiré, l'attente de la victime est levée, et la
-- victime est prévenue si elle est toujours là. Sans effet sur un ticket absent.
local function abandonner(ticket)
    local t = Tickets[ticket]
    if t == nil then return end
    Tickets[ticket] = nil
    Restants[t.victime] = nil
    -- Garde : un ticket abandonné n'a jamais de clip complet, donc aucun visionnage à effacer.
    if Vues[t.victime] and Vues[t.victime].id == ticket then Vues[t.victime] = nil end
    if not t.victimeAbsente and joueurConnecte(t.victime) then
        TriggerClientEvent('gf_killcam:videoAbort', t.victime, ticket)
    end
end

-- Envoi d'un clip gardé à un admin : les morceaux partent un par un, chacun
-- attend son temps de transfert avant le suivant. Le départ de l'admin annule
-- le reste.
local function diffuserAdmin(admin, clip)
    local morceaux = GFKillcamParts.split(clip.data, Config.Video.PartChars)
    if morceaux == nil or #morceaux == 0 then return end
    local total = #morceaux
    local envoi = {}
    EnvoiAdmin[admin] = envoi

    local function suivant(index)
        if EnvoiAdmin[admin] ~= envoi then return end
        local data = morceaux[index]
        local meta = nil
        if index == 1 then
            meta = {
                durationMs = clip.durationMs,
                killerName = clip.killerName,
                killerId = clip.killerId,
                victimName = clip.victimName,
                victimId = clip.victimId,
                weapon = clip.weapon,
                mode = clip.mode,
                killedAt = clip.killedAt,
                admin = true,
            }
        end
        TriggerLatentClientEvent('gf_killcam:videoPart', admin, Config.Video.ForwardBps,
            clip.id, index, total, data, meta)
        if index == total then
            EnvoiAdmin[admin] = nil
            return
        end
        SetTimeout(math.ceil(#data * 1000 / Config.Video.ForwardBps) + 50, function()
            suivant(index + 1)
        end)
    end

    suivant(1)
end

-- ------------------------------------------------------------------- Heure

-- Heure du serveur pour l'horloge incrustée dans la vidéo. Une réponse par
-- joueur toutes les 5 s ; un refus ne repousse pas l'échéance.
RegisterNetEvent('gf_killcam:heure', function()
    if Config.Video.Enabled ~= true then return end

    local src = source
    if not joueurConnecte(src) then return end

    local maintenant = GetGameTimer()
    local precedent = DerniereHeure[src]
    if precedent and maintenant - precedent < HEURE_INTERVALLE then return end

    DerniereHeure[src] = maintenant
    TriggerClientEvent('gf_killcam:heure', src, base + maintenant)
end)

-- ------------------------------------------------------------------- Kill

-- Au kill : un ticket est ouvert et le tueur reçoit la demande de clip. La
-- victime attend au plus WaitMs ; passé ce délai sans clip complet, le ticket
-- est abandonné.
AddEventHandler('gf:playerKilled', function(victime, tueur, arme, mode, depart)
    if depart then return end -- départ voulu : aucun clip demandé au tueur (SEC-21)
    if not Config.Enabled or Config.Video.Enabled ~= true or Store == nil then return end
    if type(mode) ~= 'string' or Config.Modes[mode] ~= true then return end
    local id = entier(victime)
    if id == nil or id < 1 then return end
    if not joueurConnecte(tueur) or tueur == victime then return end

    local maintenant = GetGameTimer()
    -- Durée demandée au tueur : bornée à 3..12 secondes.
    local secondes = math.max(3, math.min(12, Config.ReplaySeconds))
    local durationMs = secondes * 1000
    local ticket = nouveauTicket()
    -- Une victime qui a coupé la killcam est traitée comme une victime absente :
    -- rien ne lui est annoncé ni relayé, et elle n'attend pas. Le clip reste
    -- demandé au tueur, pour les admins.
    local victimeAbsente = not joueurConnecte(id) or SansKillcam[id] == true

    Tickets[ticket] = {
        victime = id,
        tueur = tueur,
        durationMs = durationMs,
        meta = {
            durationMs = durationMs,
            killerName = GetPlayerName(tueur),
            killerId = tueur,
            victimName = GetPlayerName(id) or '?',
            victimId = id,
            weapon = entier(arme) or 0,
            mode = mode,
            killedAt = base + maintenant,
            admin = false,
        },
        assemblage = GFKillcamParts.assembleur({
            delaiMs = Config.Video.WaitMs,
            maxParts = Config.Video.MaxParts,
            partChars = Config.Video.PartChars,
        }),
        total = nil,
        chars = 0,
        recus = {},
        victimeAbsente = victimeAbsente,
    }

    TriggerClientEvent('gf_killcam:clipRequest', tueur, ticket, durationMs, debitEnvoi())
    -- La victime, si elle est là et veut sa killcam, attend le clip et affiche
    -- aussitôt l'écran d'attente.
    if not victimeAbsente then
        Restants[id] = maintenant + Config.Video.WaitMs
        TriggerClientEvent('gf_killcam:pending', id, ticket, GetPlayerName(tueur) or '?')
    end
    SetTimeout(Config.Video.WaitMs, function()
        abandonner(ticket)
    end)
end)

-- ------------------------------------------------------------ Morceaux du tueur

-- Morceau du clip envoyé par le tueur. Tout refus abandonne le ticket ; un
-- morceau dont l'index est déjà reçu est ignoré sans effet.
RegisterNetEvent('gf_killcam:clipPart', function(ticket, index, total, data)
    local src = source
    if not identifiantValide(ticket) then return end
    local t = Tickets[ticket]
    if t == nil then return end
    if src ~= t.tueur then
        abandonner(ticket)
        return
    end
    if not GFKillcamParts.valide(index, total, data, Config.Video.MaxParts, Config.Video.PartChars) then
        abandonner(ticket)
        return
    end

    local i = math.tointeger(index)
    local n = math.tointeger(total)
    if t.total ~= nil and t.total ~= n then
        abandonner(ticket)
        return
    end
    if i == 1 and string.sub(data, 1, #PREFIXE_WEBM) ~= PREFIXE_WEBM then
        abandonner(ticket)
        return
    end
    if t.recus[i] then return end
    if t.chars + #data > Config.Video.MaxClipChars then
        abandonner(ticket)
        return
    end

    t.total = n
    t.recus[i] = true
    t.chars = t.chars + #data

    -- Relais immédiat à la victime, tant qu'elle est là.
    local meta = i == 1 and t.meta or nil
    if not t.victimeAbsente and joueurConnecte(t.victime) then
        TriggerLatentClientEvent('gf_killcam:videoPart', t.victime, Config.Video.ForwardBps,
            ticket, i, n, data, meta)
    end

    local maintenant = GetGameTimer()
    local clip = t.assemblage:recevoir(maintenant, ticket, i, n, data, meta)
    if clip == nil then return end

    -- Clip complet : rangé en RAM pour les admins, et la victime attend sa fin.
    Tickets[ticket] = nil
    Store:ajouter(maintenant, {
        id = ticket,
        data = clip.data,
        killedAt = t.meta.killedAt,
        killerName = t.meta.killerName,
        killerId = t.meta.killerId,
        victimName = t.meta.victimName,
        victimId = t.meta.victimId,
        weapon = t.meta.weapon,
        mode = t.meta.mode,
        durationMs = t.meta.durationMs,
    })
    -- La victime attend le transfert du dernier morceau puis 5 s pour démarrer la lecture ;
    -- ensuite, c'est son visionnage qui garde la fenêtre ouverte.
    if not t.victimeAbsente and joueurConnecte(t.victime) then
        Restants[t.victime] = maintenant + math.ceil(#data * 1000 / Config.Video.ForwardBps)
            + DEMARRAGE_LECTURE_MS
        Vues[t.victime] = { id = ticket, debut = nil }
    end
end)

-- Le tueur ne peut pas fournir le clip : abandon du ticket, s'il est le sien.
RegisterNetEvent('gf_killcam:clipFailed', function(ticket)
    local src = source
    if not identifiantValide(ticket) then return end
    local t = Tickets[ticket]
    if t == nil or src ~= t.tueur then return end
    abandonner(ticket)
end)

-- --------------------------------------------------------------- Admins

-- Liste des clips gardés, du plus récent au plus ancien. Une demande par
-- seconde au plus ; seuls les admins reçoivent une réponse.
RegisterNetEvent('gf_killcam:adminList', function()
    local src = source
    if not joueurConnecte(src) then return end

    local maintenant = GetGameTimer()
    local precedent = DerniereListe[src]
    if precedent and maintenant - precedent < LISTE_INTERVALLE then return end
    DerniereListe[src] = maintenant

    if Store == nil or not estAdmin(src) then return end
    TriggerClientEvent('gf_killcam:adminList', src, Store:liste(maintenant))
end)

-- Visionnage d'un clip gardé, demandé par un admin.
RegisterNetEvent('gf_killcam:adminWatch', function(id)
    local src = source
    if Store == nil or not identifiantValide(id) then return end
    if not joueurConnecte(src) or EnvoiAdmin[src] ~= nil then return end
    if not estAdmin(src) then return end

    local clip = Store:get(id, GetGameTimer())
    if clip == nil then return end
    diffuserAdmin(src, clip)
end)

-- ---------------------------------------------------------------- Visionnage

-- La victime regarde son clip : viewing(id, true) repousse la fin de son attente de
-- réapparition de 2,5 s, sans dépasser MaxWatchMs depuis le premier message ;
-- viewing(id, false) la lève aussitôt. Seul le clip complet de la victime compte
-- (identifiant vérifié, joueur vérifié). Un true par 400 ms et par joueur, les autres
-- sont ignorés sans repousser l'échéance ; un false n'est pas limité, pour que la
-- fermeture ne soit jamais ignorée.
RegisterNetEvent('gf_killcam:viewing', function(id, ouvert)
    local src = source
    if not identifiantValide(id) or type(ouvert) ~= 'boolean' then return end
    if not joueurConnecte(src) then return end
    local vue = Vues[src]
    if vue == nil or vue.id ~= id then return end

    if ouvert == false then
        Vues[src] = nil
        Restants[src] = nil
        return
    end

    local maintenant = GetGameTimer()
    local precedent = DerniereVue[src]
    if precedent and maintenant - precedent < VUE_INTERVALLE then return end
    DerniereVue[src] = maintenant

    if vue.debut == nil then vue.debut = maintenant end
    Restants[src] = math.min(maintenant + FENETRE_VUE_MS, vue.debut + Config.Video.MaxWatchMs)
end)

-- ------------------------------------------------------------- Préférence

-- Le joueur a coupé (false) ou remis (true) la killcam dans ses Paramètres. Le
-- choix ne vaut que pour ses propres morts à venir : il ne voit plus de killcam
-- et n'attend plus de clip. Seul un booléen est lu ; pas de limite de fréquence,
-- le message ne fait que poser ou retirer un drapeau.
RegisterNetEvent('gf_killcam:preference', function(active)
    local src = source
    if type(active) ~= 'boolean' or not joueurConnecte(src) then return end
    SansKillcam[src] = (active == false) or nil
end)

-- ------------------------------------------------------------------ Départs

-- Un joueur qui part ne reçoit plus rien, et ses attentes sont levées.
-- Tueur parti : le ticket est abandonné, la victime est prévenue. Victime
-- partie : le clip continue pour les admins, mais plus rien ne lui est relayé.
AddEventHandler('playerDropped', function()
    local src = source
    Restants[src] = nil
    DerniereHeure[src] = nil
    DerniereListe[src] = nil
    DerniereVue[src] = nil
    EnvoiAdmin[src] = nil
    Vues[src] = nil
    SansKillcam[src] = nil

    local aAbandonner = {}
    for ticket, t in pairs(Tickets) do
        if t.tueur == src then
            aAbandonner[#aAbandonner + 1] = ticket
        elseif t.victime == src then
            t.victimeAbsente = true
        end
    end
    for _, ticket in ipairs(aAbandonner) do
        abandonner(ticket)
    end
end)

-- ------------------------------------------------------------------- Export

exports('RemainingMs', function(victime)
    local echeance = Restants[victime]
    if not echeance then return 0 end
    local reste = echeance - GetGameTimer()
    if reste <= 0 then return 0 end
    return math.floor(reste)
end)
