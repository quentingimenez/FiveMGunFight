-- =============================================================================
--  gf_killcam - SERVEUR
--  Réception des échantillons, horodatage, construction et envoi des clips.
--  Aucun identifiant (license, ip, ...) n'est jamais inclus dans un clip.
-- =============================================================================

-- Tampons par joueur : liste d'échantillons horodatés (horloge serveur).
local Tampons = {}
-- Dernier lot accepté par joueur (horloge serveur), pour le rate-limit.
local DernierLot = {}
-- Fin du clip en cours par victime (horloge serveur).
local Restants = {}
-- Demandes de clip video en attente : ticket -> { victime, tueur, durationMs, echeance }.
local EnAttente = {}
-- Compteur des tickets : garantit l'unicite meme si math.random se repete.
local compteurTicket = 0
-- Heure serveur (UTC) estimee : base + GetGameTimer(). Fixee une fois au
-- chargement pour ne pas suivre les changements de l'horloge systeme.
local base = os.time() * 1000 - GetGameTimer()
-- Derniere reponse d'heure par joueur (horloge serveur), pour le rate-limit.
local DerniereHeure = {}
local HEURE_INTERVALLE = 5000

-- ---------------------------------------------------------------- Utilitaires

-- Entier (nombre sans partie fractionnaire), utilisé pour les ids de joueurs.
local function estEntier(n)
    return math.tointeger(n) ~= nil
end

-- Mode courant d'un joueur, sous pcall : une ressource absente ne doit jamais
-- interrompre le handler. Retourne nil si le mode n'est pas lisible.
local function modeJoueur(src)
    local ok, mode = pcall(function() return exports.gf_core:GetMode(src) end)
    if ok and type(mode) == 'string' then return mode end
    return nil
end

-- Dernier échantillon d'un tampon (ou nil si le tampon est vide).
local function dernier(tampon)
    if not tampon or #tampon == 0 then return nil end
    return tampon[#tampon]
end

-- Distance 3D entre deux échantillons (positions du ped).
local function distance3d(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- ------------------------------------------------------------------- Video

-- Un clip video fait 1 a 4 segments : chacun commence par l'ID EBML
-- (1A 45 DF A3, soit « GkXf » en base64 ; le 5e octet est la taille, qui varie)
-- et reste sous le plafond unitaire. Le plafond unitaire est le plafond total
-- (Config.Video.MaxClipChars) : 12 s a 1,5 Mbit/s font 3 M de caracteres en
-- base64, et un VP8 qui depasse la cible ne doit pas etre jete faute de marge.
local SEGMENTS_MAX = 4
local SEGMENT_CHARS = 4 * 1024 * 1024
local PREFIXE_WEBM = 'GkXf'

-- Ticket court et unique : seuls les caracteres [%w%-] sont acceptes par le
-- client, et un ticket deja en attente n'est jamais reutilise.
local function nouveauTicket()
    local ticket
    repeat
        compteurTicket = compteurTicket + 1
        ticket = ('k%d-%x'):format(compteurTicket, math.random(0, 0xffffff))
    until EnAttente[ticket] == nil
    return ticket
end

-- Poids total du clip en caracteres base64 : sert a estimer le temps de
-- transfert latent avant de fixer l'attente de reapparition.
local function poidsChars(segments)
    local total = 0
    for i = 1, #segments do
        total = total + #segments[i]
    end
    return total
end

-- Vrai si les segments forment un clip WebM plausible : table, 1 a 4 chaines,
-- plafond par segment puis plafond total, prefixe EBML en tete de chacun.
local function segmentsValides(segments)
    if type(segments) ~= 'table' then return false end
    local nombre = #segments
    if nombre < 1 or nombre > SEGMENTS_MAX then return false end

    local total = 0
    for i = 1, nombre do
        local segment = segments[i]
        if type(segment) ~= 'string' then return false end
        if #segment > SEGMENT_CHARS then return false end
        if string.sub(segment, 1, #PREFIXE_WEBM) ~= PREFIXE_WEBM then return false end
        total = total + #segment
    end

    return total <= Config.Video.MaxClipChars
end

-- ------------------------------------------------------------------- Heure

-- Heure du serveur pour l'horloge incrustee dans la video. Une reponse par
-- joueur toutes les 5 s ; un refus ne repousse pas l'echeance.
RegisterNetEvent('gf_killcam:heure', function()
    if Config.Video.Enabled ~= true then return end

    local src = source
    if type(src) ~= 'number' or src <= 0 then return end
    if GetPlayerName(src) == nil then return end

    local maintenant = GetGameTimer()
    local precedent = DerniereHeure[src]
    if precedent and maintenant - precedent < HEURE_INTERVALLE then return end

    DerniereHeure[src] = maintenant
    TriggerClientEvent('gf_killcam:heure', src, base + maintenant)
end)

-- ---------------------------------------------------------------- Réception

RegisterNetEvent('gf_killcam:samples', function(lot)
    local src = source

    -- Le mode est relu à chaque lot : un joueur peut changer de mode à tout moment.
    local ok, mode = pcall(function() return exports.gf_core:GetMode(src) end)
    if not (ok and type(mode) == 'string' and Config.Modes[mode] == true) then return end

    -- Rate-limit strict : un lot par 700 ms. Un lot trop tôt est refusé sans
    -- repousser l'échéance, afin qu'un envoi à >= 700 ms soit accepté.
    local maintenant = GetGameTimer()
    local precedent = DernierLot[src]
    if precedent and maintenant - precedent < 700 then return end
    DernierLot[src] = maintenant

    local propre = GFKillcamTrack.clean(lot)
    if not propre or #propre == 0 then return end

    -- Horodatage serveur : le dernier échantillon vaut maintenant, les
    -- précédents sont espacés de SampleMs. Les valeurs de Config sont relues
    -- à chaque appel pour rester testables.
    local sampleMs = Config.SampleMs
    for i = 1, #propre do
        propre[i].t = maintenant - (#propre - i) * sampleMs
    end

    local tampon = Tampons[src]
    if not tampon then
        tampon = {}
        Tampons[src] = tampon
    end
    for i = 1, #propre do
        tampon[#tampon + 1] = propre[i]
    end

    -- Bornage du tampon à BufferSeconds.
    local limite = maintenant - Config.BufferSeconds * 1000
    while #tampon > 0 and tampon[1].t < limite do
        table.remove(tampon, 1)
    end
end)

-- ---------------------------------------------------------------- Clip

AddEventHandler('gf:playerKilled', function(victime, tueur, arme, mode)
    if not Config.Enabled then return end
    if type(mode) ~= 'string' or Config.Modes[mode] ~= true then return end
    if not estEntier(tueur) then return end
    if GetPlayerName(tueur) == nil then return end
    if tueur == victime then return end

    local tamponTueur = Tampons[tueur]
    if not tamponTueur or #tamponTueur == 0 then return end

    local maintenant = GetGameTimer()
    -- Le clip de donnees reste borne a 12 secondes (3 au minimum) : au-dela,
    -- le rejeu coute plus qu'il n'apporte.
    local secondes = math.max(3, math.min(12, Config.ReplaySeconds))

    local clip = {
        killer = {
            id = tueur,
            name = GetPlayerName(tueur),
            samples = GFKillcamTrack.slice(tamponTueur, maintenant, secondes),
        },
        victim = { id = victime, name = GetPlayerName(victime) or '?', samples = {} },
        others = {},
        weapon = estEntier(arme) and arme or 0,
        duration = secondes,
    }

    -- Le tampon peut être non vide mais ne contenir aucun échantillon dans la
    -- fenêtre de rejeu : inutile d'envoyer un clip vide ni de lancer Restants.
    if not clip.killer.samples or #clip.killer.samples == 0 then return end

    local tamponVictime = Tampons[victime]
    if tamponVictime and #tamponVictime > 0 then
        clip.victim.samples = GFKillcamTrack.slice(tamponVictime, maintenant, secondes)
    end

    -- Voisins du tueur : même mode, proches dans l'espace, ids triés et limités.
    local reference = dernier(tamponTueur)
    local rayon = Config.OthersRadius
    local candidats = {}
    for _, idStr in ipairs(GetPlayers()) do
        local id = tonumber(idStr)
        if id and id ~= tueur and id ~= victime and estEntier(id) then
            local tampon = Tampons[id]
            local dernierSample = dernier(tampon)
            if dernierSample and reference and modeJoueur(id) == mode
                and distance3d(dernierSample, reference) <= rayon then
                candidats[#candidats + 1] = id
            end
        end
    end
    table.sort(candidats)

    local maxOthers = Config.MaxOthers
    for i = 1, math.min(maxOthers, #candidats) do
        local id = candidats[i]
        local samples = GFKillcamTrack.slice(Tampons[id], maintenant, secondes)
        if samples and #samples > 0 then
            clip.others[#clip.others + 1] = {
                id = id,
                name = GetPlayerName(id) or '?',
                samples = samples,
            }
        end
    end

    -- La victime ne doit pas reapparaitre avant la fin du clip, video ou
    -- repli : la marge couvre le transfert du clip, et n'a pas lieu d'etre
    -- quand la video est desactivee (aucun transfert a attendre).
    local marge = 0
    if Config.Video.Enabled then marge = Config.Video.MarginMs end
    Restants[victime] = maintenant + secondes * 1000 + marge

    if not Config.Video.Enabled then
        TriggerLatentClientEvent('gf_killcam:play', victime, 250000, clip)
        return
    end

    -- Demande du clip video au tueur. Le repli par timeout garde le clip de
    -- donnees deja construit : la victime ne reste pas sans image.
    local ticket = nouveauTicket()
    EnAttente[ticket] = {
        victime = victime,
        tueur = tueur,
        durationMs = secondes * 1000,
        -- Le clip de donnees est garde sous la main : si le tueur part avant de
        -- rendre son clip, le repli part sans attendre l'echeance.
        clip = clip,
    }
    TriggerClientEvent('gf_killcam:clipRequest', tueur, ticket, secondes * 1000)

    SetTimeout(Config.Video.WaitMs, function()
        local attente = EnAttente[ticket]
        if not attente then return end
        EnAttente[ticket] = nil
        TriggerLatentClientEvent('gf_killcam:play', attente.victime, 250000, attente.clip)
        Restants[attente.victime] = GetGameTimer() + secondes * 1000 + 300
    end)
end)

-- ---------------------------------------------------------------- Clip video

-- Clip video rendu par le tueur (transfert latent). Tout refus laisse
-- l'attente en place : le repli par timeout enverra le clip de donnees.
RegisterNetEvent('gf_killcam:clip', function(ticket, segments)
    local tueur = source

    -- Formulaire du ticket : type et longueur, avant toute lecture de table.
    if type(ticket) ~= 'string' or #ticket > 48 then return end

    local attente = EnAttente[ticket]
    if not attente then return end
    if tueur ~= attente.tueur then return end
    if GetPlayerName(attente.victime) == nil then return end
    if not segmentsValides(segments) then return end

    -- Succes : l'attente disparait, donc le repli par timeout ne jouera plus.
    EnAttente[ticket] = nil
    TriggerLatentClientEvent('gf_killcam:playVideo', attente.victime, Config.Video.Bps,
        segments, attente.durationMs, GetPlayerName(tueur))
    -- La page de lecture ne recoit le clip qu'apres le transfert latent, et
    -- reste ouverte jusqu'a durationMs + EndMarginMs apres sa reception : la
    -- victime ne doit donc pas reapparaitre avant la fin du transfert, sinon
    -- elle revient sous la page qui tient encore le focus (200 ms de garde).
    local transfertMs = math.ceil(poidsChars(segments) * 1000 / Config.Video.Bps)
    Restants[attente.victime] = GetGameTimer() + attente.durationMs
        + (Config.Video.EndMarginMs or 3000) + transfertMs + 200
end)

-- ---------------------------------------------------------------- Export

exports('RemainingMs', function(victime)
    local echeance = Restants[victime]
    if not echeance then return 0 end
    local reste = echeance - GetGameTimer()
    if reste <= 0 then return 0 end
    return math.floor(reste)
end)

-- ---------------------------------------------------------------- Nettoyage

AddEventHandler('playerDropped', function()
    local src = source
    Tampons[src] = nil
    DernierLot[src] = nil
    Restants[src] = nil
    DerniereHeure[src] = nil

    -- Une attente de clip video dont le tueur part ne peut plus aboutir : la
    -- victime recoit tout de suite le repli de donnees, sans attendre
    -- l'echeance. Si c'est la victime qui part, il n'y a plus personne a servir.
    local perimees = {}
    for ticket, attente in pairs(EnAttente) do
        if attente.tueur == src or attente.victime == src then
            perimees[#perimees + 1] = ticket
        end
    end
    for i = 1, #perimees do
        local ticket = perimees[i]
        local attente = EnAttente[ticket]
        EnAttente[ticket] = nil
        if attente and attente.tueur == src and attente.victime ~= src
            and GetPlayerName(attente.victime) ~= nil then
            TriggerLatentClientEvent('gf_killcam:play', attente.victime, 250000, attente.clip)
            Restants[attente.victime] = GetGameTimer() + attente.durationMs + 300
        end
    end
end)

AddEventHandler('gf:modeLeft', function(src)
    Tampons[src] = nil
    DernierLot[src] = nil
    -- Restants est volontairement conservé : le clip déjà envoyé doit finir.
end)
