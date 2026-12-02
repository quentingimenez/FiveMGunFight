-- =============================================================================
--  gf_killcam - CAPTURE (client)
--  Killcam video : la page NUI du tueur encode l'anneau des dernieres secondes
--  et rend un clip que la victime relit. Ce fichier ne decide de rien : il
--  transmet les ordres du serveur a la page et les clips rendus au serveur.
--  Le repli (killcam de donnees) reste entierement cote serveur.
-- =============================================================================

-- luacheck: globals GFKillcamRecord GFKillcamReplay

-- Tickets recus et non encore rendus : ticket -> echeance (horloge client).
-- Un ticket absent, expire ou rendu en echec laisse jouer le repli serveur.
local Attente = {}

-- Longueur maximale d'un ticket accepte par le contrat reseau.
local TICKET_MAX = 48

-- Jeton de la lecture video en cours : un arret, une nouvelle lecture ou le
-- delai de securite invalident les jetons precedents.
local session = 0

-- Delai de securite apres la fin annoncee du clip (rendu du focus NUI),
-- partage avec le serveur pour que la victime ne reapparaisse pas avant. Lu a
-- chaque lecture : une config rechargee en jeu s'applique sans redemarrage.
local function margeFinMs()
    return Config.Video.EndMarginMs or 3000
end

-- ------------------------------------------------------------------- Init

-- Envoie a la page la configuration de capture (resolution, debit, anneau).
-- Appelee au chargement et sur killcamReady : la page peut charger apres ce
-- fichier et a alors besoin des valeurs a nouveau.
local function envoyerInit()
    local video = Config.Video
    SendNUIMessage({
        action = 'init',
        config = {
            width = video.Width,
            height = video.Height,
            fps = video.Fps,
            bitrate = video.Bitrate,
            ringMs = video.RingMs,
            maxClipChars = video.MaxClipChars,
        },
    })
end

envoyerInit()

-- Etat precedent de la capture : nil tant que la premiere comparaison n'a pas
-- eu lieu. On n'envoie un ordre a la page qu'au changement d'etat.
local etatPrecedent = nil

-- La page vient de (re)charger : un start deja envoye est perdu, la boucle
-- reprend donc depuis le debut.
RegisterNUICallback('killcamReady', function(_, cb)
    envoyerInit()
    etatPrecedent = nil
    cb({ ok = true })
end)

-- ------------------------------------------------------------------- Horloge

-- Horloge client au moment de la demande d'heure, nil si aucune demande
-- n'attend de reponse. Sert a corriger l'heure de la moitie de l'aller-retour.
local heureDemandee = nil

-- Demande l'heure du serveur : la reponse arrive par gf_killcam:heure.
local function demanderHeure()
    heureDemandee = GetGameTimer()
    TriggerServerEvent('gf_killcam:heure')
end

-- Reponse du serveur (heure UTC en millisecondes) : ignoree si elle n'est pas
-- un nombre fini strictement positif ou si aucune demande n'est en attente.
RegisterNetEvent('gf_killcam:heure', function(epochMs)
    if type(epochMs) ~= 'number' or epochMs ~= epochMs or epochMs <= 0 or epochMs == math.huge then return end
    if heureDemandee == nil then return end
    local rtt = GetGameTimer() - heureDemandee
    SendNUIMessage({ action = 'horloge', epochMs = epochMs + math.floor(rtt / 2) })
    heureDemandee = nil
end)

-- ------------------------------------------------------------- Relais du HUD

-- Chaque message deja envoye par gf_ui a sa page part aussi dans la capture :
-- la page de la killcam redessine le HUD dans l'image video.
AddEventHandler('gf_ui:hudMessage', function(msg)
    if Config.Video.Enabled == true and type(msg) == 'table' then
        SendNUIMessage({ action = 'hud', message = msg })
    end
end)

-- -------------------------------------------------------------- Enregistrement

-- Avant chaque start : identite du joueur, etat du HUD gf_ui et heure serveur.
-- La page dispose ainsi de tout ce qu'il faut pour dessiner l'image des le
-- premier instant de la capture.
local function preparerCapture()
    SendNUIMessage({
        action = 'identite',
        nom = GetPlayerName(PlayerId()),
        id = GetPlayerServerId(PlayerId()),
    })

    local ok, etat = pcall(function() return exports.gf_ui:GetHudState() end)
    if not ok or type(etat) ~= 'table' then etat = {} end
    SendNUIMessage({ action = 'hudEtat', etat = etat })

    demanderHeure()
end

-- Prochaine demande periodique d'heure (nil quand la capture est arretee).
-- Un start la planifie a maintenant + ClockMs : preparerCapture a deja demande
-- l'heure, il ne faut pas doubler la demande au demarrage.
local prochaineHeure = nil

CreateThread(function()
    while true do
        local maintenant = GetGameTimer()
        local mode = LocalPlayer.state.gf_mode
        local autorise = Config.Video.Enabled == true and GFKillcamRecord ~= nil
            and GFKillcamRecord.peutEnregistrer() == true

        local precedent = etatPrecedent
        etatPrecedent = { autorise = autorise, mode = mode }

        if precedent == nil then
            -- Premier passage : on aligne la capture sur l'etat courant, sans
            -- envoyer d'arret a une page qui vient de charger.
            if autorise then
                preparerCapture()
                SendNUIMessage({ action = 'start' })
                prochaineHeure = maintenant + Config.Video.ClockMs
            end
        elseif autorise and not precedent.autorise then
            preparerCapture()
            SendNUIMessage({ action = 'start' })
            prochaineHeure = maintenant + Config.Video.ClockMs
        elseif not autorise and precedent.autorise then
            SendNUIMessage({ action = 'stop' })
            prochaineHeure = nil
        elseif autorise and precedent.autorise and precedent.mode ~= mode then
            -- Deux modes actifs ne partagent pas le meme anneau : on le vide,
            -- et le nouveau start redemande aussitot l'heure du serveur.
            SendNUIMessage({ action = 'stop' })
            preparerCapture()
            SendNUIMessage({ action = 'start' })
            prochaineHeure = maintenant + Config.Video.ClockMs
        elseif autorise and prochaineHeure ~= nil and maintenant >= prochaineHeure then
            -- La capture dure : on rafraichit l'heure sans repasser par un start.
            demanderHeure()
            prochaineHeure = maintenant + Config.Video.ClockMs
        end

        Wait(500)
    end
end)

-- -------------------------------------------------------------- Clip demande

-- Le serveur demande au tueur le clip des dernieres secondes : le ticket est
-- memorise avec son echeance, le clip revient par la page (killcamClip).
RegisterNetEvent('gf_killcam:clipRequest', function(ticket, durationMs)
    if type(ticket) ~= 'string' or #ticket > TICKET_MAX then return end

    Attente[ticket] = GetGameTimer() + Config.Video.WaitMs
    SendNUIMessage({ action = 'clip', ticket = ticket, durationMs = durationMs })
end)

-- ---------------------------------------------------------------- Clip rendu

-- La page rend le clip, ou annonce son echec. La reponse du callback part
-- toujours en premier : la page ne doit jamais attendre.
RegisterNUICallback('killcamClip', function(body, cb)
    cb({ ok = true })

    if type(body) ~= 'table' then return end
    local ticket = body.ticket
    if type(ticket) ~= 'string' then return end

    local echeance = Attente[ticket]
    if echeance == nil then return end
    -- Le ticket est consomme dans tous les cas : un echec de la page ne doit pas
    -- laisser une entree morte jusqu'a l'echeance, ni etre rejoue par elle.
    Attente[ticket] = nil
    if GetGameTimer() > echeance then return end
    if body.ok ~= true then return end

    TriggerLatentServerEvent('gf_killcam:clip', Config.Video.Bps, ticket, body.segments)
end)

-- ------------------------------------------------------------------- Lecture

-- Calque NUI : la killcam empile son nom pendant la lecture, comme les menus
-- du depot, pour que gf_ui sache qui detient le focus.
local CALQUE = GetCurrentResourceName()

-- Le calque n'est empile qu'une fois par lecture : pop sans push laisserait la
-- pile gf_ui desequilibree.
local calquePose = false

local function pousserCalque()
    if calquePose then return end
    calquePose = true
    pcall(function() exports.gf_ui:PushLayer(CALQUE) end)
end

local function retirerCalque()
    if not calquePose then return end
    calquePose = false
    pcall(function() exports.gf_ui:PopLayer(CALQUE) end)
end

-- Ferme la lecture video en cours : rendu du focus NUI et fermeture de la
-- page. Le jeton change pour que le delai de securite ne fasse rien ensuite.
local function fermerLecture()
    session = session + 1
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    -- En dernier : le lobby reprend le focus apres nous.
    retirerCalque()
end

RegisterNUICallback('killcamEnded', function(_, cb)
    fermerLecture()
    cb({ ok = true })
end)

RegisterNUICallback('killcamSkip', function(_, cb)
    fermerLecture()
    cb({ ok = true })
end)

-- La page signale une erreur de lecture : meme sortie qu'un arret, sinon le
-- focus NUI resterait pris.
RegisterNUICallback('killcamError', function(_, cb)
    fermerLecture()
    cb({ ok = true })
end)

-- Incident de capture : journal client seulement. Il ne ferme aucune lecture et
-- ne touche pas au focus.
RegisterNUICallback('captureError', function(body, cb)
    cb({ ok = true })
    local raison = type(body) == 'table' and body.reason or nil
    print(('[gf_killcam] capture : %s'):format(tostring(raison):sub(1, 160)))
end)

-- Lecture du clip video chez la victime. Le rejeu de donnees est ferme d'abord :
-- une seule killcam occupe le focus NUI.
RegisterNetEvent('gf_killcam:playVideo', function(segments, durationMs, killerName)
    if type(segments) ~= 'table' or #segments == 0 then return end
    if type(durationMs) ~= 'number' then return end

    if GFKillcamReplay ~= nil then
        GFKillcamReplay.stop()
    end

    session = session + 1
    local jeton = session

    pousserCalque()
    -- Curseur actif : le bouton « Passer » de la page doit etre cliquable.
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'play',
        segments = segments,
        durationMs = durationMs,
        killerName = type(killerName) == 'string' and killerName or '?',
    })

    -- Securite : si la page ne rend jamais la main, focus rendu et page fermee.
    SetTimeout(durationMs + margeFinMs(), function()
        if session ~= jeton then return end
        fermerLecture()
    end)
end)

-- Arret de la ressource : rendu du focus NUI, sinon le joueur reste bloque.
AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        SetNuiFocus(false, false)
        retirerCalque()
    end
end)
