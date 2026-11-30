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
            segmentMs = video.SegmentMs,
            maxClipChars = video.MaxClipChars,
        },
    })
end

envoyerInit()

RegisterNUICallback('killcamReady', function(_, cb)
    envoyerInit()
    cb({ ok = true })
end)

-- -------------------------------------------------------------- Enregistrement

-- Etat precedent de la capture : nil tant que la premiere comparaison n'a pas
-- eu lieu. On n'envoie un ordre a la page qu'au changement d'etat.
local etatPrecedent = nil

CreateThread(function()
    while true do
        local mode = LocalPlayer.state.gf_mode
        local autorise = Config.Video.Enabled == true and GFKillcamRecord ~= nil
            and GFKillcamRecord.peutEnregistrer() == true

        local precedent = etatPrecedent
        etatPrecedent = { autorise = autorise, mode = mode }

        if precedent == nil then
            -- Premier passage : on aligne la capture sur l'etat courant, sans
            -- envoyer d'arret a une page qui vient de charger.
            if autorise then SendNUIMessage({ action = 'start' }) end
        elseif autorise and not precedent.autorise then
            SendNUIMessage({ action = 'start' })
        elseif not autorise and precedent.autorise then
            SendNUIMessage({ action = 'stop' })
        elseif autorise and precedent.autorise and precedent.mode ~= mode then
            -- Deux modes actifs ne partagent pas le meme anneau : on le vide.
            SendNUIMessage({ action = 'stop' })
            SendNUIMessage({ action = 'start' })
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
