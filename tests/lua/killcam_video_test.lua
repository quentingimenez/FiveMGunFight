-- =============================================================================
--  gf_killcam - killcam video : protocole serveur et capture client.
--  Cote serveur : ticket, attente, validation du clip rendu par le tueur,
--  repli sur le clip de donnees apres WaitMs, plafond de ReplaySeconds.
--  Cote client : init de la page, ordres start/stop, clipRequest -> clip,
--  lecture video et focus NUI (avec son delai de securite).
--
--  package.path = (os.getenv('GF_ROOT') or '.') .. '/tests/lua/lib/?.lua;' .. package.path
--  lua5.4 tests/lua/killcam_video_test.lua   (GF_ROOT = racine du depot)
-- =============================================================================

local RACINE = os.getenv('GF_ROOT') or '.'
package.path = RACINE .. '/tests/lua/lib/?.lua;' .. package.path

local F = require('fivem')
local T = require('assert')

local RESSOURCE = 'server-data/resources/[gunfight]/gf_killcam/'

-- Prefixe EBML (1A 45 DF A3) en base64 : tete obligatoire d'un segment WebM.
-- Prefixe reel du muxeur : base64 de l'ID EBML 1A 45 DF A3 (3 octets pleins).
local PREFIXE = 'GkXf'
-- Taille d'un segment encore prevu par le contrat, en caracteres.
local SEGMENT_MAX = 4 * 1024 * 1024
-- Base de l'heure serveur dans les tests : os.time() y est fige a 1700000000.
local BASE_HEURE = 1700000000 * 1000

-- ------------------------------------------------------------------- Helpers

-- Evenements reseau envoyes sous ce nom, dans l'ordre d'emission.
local function evenements(sb, nom)
    local trouves = {}
    for i = 1, #sb.sent do
        if sb.sent[i].nom == nom then trouves[#trouves + 1] = sb.sent[i] end
    end
    return trouves
end

-- Liste des actions NUI envoyees a la page, dans l'ordre.
local function actions(sb)
    local liste = {}
    for i = 1, #sb.nuiMessages do liste[i] = sb.nuiMessages[i].action end
    return liste
end

-- Remet a zero les traces d'un bac a sable (messages NUI, focus).
local function vider(sb)
    sb.nuiMessages = {}
    sb.focusCalls = {}
    sb.focus = nil
end

-- ---------------------------------------------------------------- Serveur

-- Faux serveur : joueurs 1 (victime), 2 (tueur) et 3 (temoin), tous en attaque.
local function serveur()
    local noms = { [1] = 'Victime', [2] = 'Tueur', [3] = 'Temoin' }
    local modes = { [1] = 'attack', [2] = 'attack', [3] = 'attack' }
    local connectes = { 1, 2, 3 }

    local sb = F.sandbox({
        resource = 'gf_killcam',
        globals = {
            -- Horloge systeme figee : la base de l'heure serveur est deterministe.
            os = { time = function() return 1700000000 end },
            GetPlayerName = function(id) return noms[id] end,
            GetPlayers = function()
                local liste = {}
                for i = 1, #connectes do liste[i] = tostring(connectes[i]) end
                return liste
            end,
        },
        exports = {
            gf_core = {
                -- Appelee par exports.gf_core:GetMode(src) : self en premier.
                GetMode = function(_, id) return modes[id] end,
            },
        },
    })

    sb:load(RESSOURCE .. 'config.lua')
    -- Ce test couvre le flux vidéo : il l'active, quelle que soit la valeur
    -- par défaut de config.lua (coupée, voir docs/killcam.md).
    sb.env.Config.Video.Enabled = true
    for _, fichier in ipairs({ 'track.lua', 'server.lua' }) do
        sb:load(RESSOURCE .. fichier)
    end

    sb.noms = noms
    sb.modes = modes
    sb.connectes = connectes
    return sb
end

-- Un lot d'echantillons valides (le serveur horodate lui-meme les instants).
local function lot()
    local liste = {}
    for i = 1, 3 do
        liste[i] = {
            t = 0, x = 0, y = 0, z = 0, h = 0,
            cx = 0, cy = 0, cz = 0, rx = 0, ry = 0, rz = 0,
            w = 0, a = false, s = false, v = 0,
        }
    end
    return liste
end

-- Envoie un lot du joueur src (rate-limit serveur : un lot par 700 ms).
local function envoyerLot(sb, src)
    sb.env.source = src
    sb.events['gf_killcam:samples'][1](lot())
end

-- Tueur 2 tue la victime 1 : le serveur demande le clip video au tueur.
local function jouer(sb)
    envoyerLot(sb, 2)
    sb:advance(1000)
    sb.sent = {}
    sb.events['gf:playerKilled'][1](1, 2, 24, 'attack')
end

-- Ticket du dernier clipRequest emis (nil si aucun).
local function ticketDe(sb)
    local liste = evenements(sb, 'gf_killcam:clipRequest')
    local dernier = liste[#liste]
    return dernier and dernier.args[1]
end

-- Le client du tueur rend son clip (evenement latent, source = tueur).
local function rendre(sb, ticket, segments, src)
    sb.env.source = src or 2
    sb.events['gf_killcam:clip'][1](ticket, segments)
    sb.env.source = 1
end

-- Emet une demande d'heure pour le joueur src (source remise a 1 ensuite).
local function demanderHeure(sb, src)
    sb.env.source = src
    sb.events['gf_killcam:heure'][1]()
    sb.env.source = 1
end

-- Segment WebM factice de la taille demandee, avec le bon prefixe.
local function segment(taille)
    return PREFIXE .. string.rep('A', math.max(0, taille - #PREFIXE))
end

-- --------------------------------------------------- Serveur : cas nominaux

local sb = serveur()
assert(sb.events['gf_killcam:samples'] and sb.events['gf_killcam:samples'][1],
    'handler gf_killcam:samples absent')
assert(sb.events['gf:playerKilled'] and sb.events['gf:playerKilled'][1],
    'handler gf:playerKilled absent')
assert(sb.events['gf_killcam:clip'] and sb.events['gf_killcam:clip'][1],
    'handler gf_killcam:clip absent')

-- Cas 1 : un kill demande le clip au tueur, avec un ticket court et unique.
jouer(sb)
local demande = evenements(sb, 'gf_killcam:clipRequest')[1]
T.check(demande ~= nil, 'cas 1 : clipRequest emis vers le tueur')
T.equal(demande.cible, 2, 'cas 1 : clipRequest destine au tueur')
T.equal(demande.args[2], 8000, 'cas 1 : duree demandee = ReplaySeconds')
local ticket = demande.args[1]
T.check(type(ticket) == 'string', 'cas 1 : ticket sous forme de chaine')
T.check(#ticket <= 48, 'cas 1 : ticket de 48 caracteres au plus')
T.check(ticket:match('^k%d+%-%x+$') ~= nil, 'cas 1 : ticket [%w%-] uniquement')
T.equal(sb.provided.RemainingMs(1), 8000 + 2500, 'cas 1 : Restants pose avec la marge video')
T.equal(sb.provided.RemainingMs(99), 0, 'cas 1 : RemainingMs inconnu = 0')

-- Cas 2 : un ticket inconnu est ignore, le repli par timeout joue ensuite.
local avant = #evenements(sb, 'gf_killcam:playVideo')
rendre(sb, 'k999-abc', { segment(32) })
T.equal(#evenements(sb, 'gf_killcam:playVideo'), avant,
    'cas 2 : ticket inconnu ignore, pas de playVideo')
sb:advance(sb.env.Config.Video.WaitMs)
local replis = evenements(sb, 'gf_killcam:play')
T.equal(#replis, 1, 'cas 2 : repli de donnees apres WaitMs')
T.equal(replis[1].cible, 1, 'cas 2 : repli destine a la victime')
T.equal(replis[1].args[1], 250000, 'cas 2 : repli au debit de 250000')
T.equal(replis[1].args[2].duration, 8, 'cas 2 : clip de donnees de 8 secondes')
T.equal(sb.provided.RemainingMs(1), 8000 + 300, 'cas 2 : Restants recalcule apres le repli')

-- Cas 3 : le clip d'un autre joueur que le tueur attendu est ignore.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
rendre(sb, ticket, { segment(32) }, 3)
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0, 'cas 3 : clip d un autre tueur refuse')
sb:advance(sb.env.Config.Video.WaitMs)
T.equal(#evenements(sb, 'gf_killcam:play'), 1, 'cas 3 : le repli joue quand meme apres le refus')

-- Cas 4 : un segment au-dela du plafond unitaire est refuse.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
rendre(sb, ticket, { segment(SEGMENT_MAX + 1) })
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0, 'cas 4 : segment trop gros refuse')
sb:advance(sb.env.Config.Video.WaitMs)
T.equal(#evenements(sb, 'gf_killcam:play'), 1, 'cas 4 : repli apres refus')

-- Cas 5 : un total au-dela du plafond du contrat est refuse.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
rendre(sb, ticket, { segment(1572864), segment(1572864), segment(1572864) })
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0,
    'cas 5 : total du clip au-dessus du plafond refuse')
sb:advance(sb.env.Config.Video.WaitMs)
T.equal(#evenements(sb, 'gf_killcam:play'), 1, 'cas 5 : repli apres refus')

-- Cas 6 : un segment sans prefixe EBML est refuse.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
rendre(sb, ticket, { string.rep('A', 64) })
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0,
    'cas 6 : prefixe EBML absent, clip refuse')
sb:advance(sb.env.Config.Video.WaitMs)
T.equal(#evenements(sb, 'gf_killcam:play'), 1, 'cas 6 : repli apres refus')

-- Cas 7 : ticket trop long ou d'un autre type, ou segments non conformes.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
rendre(sb, string.rep('k', 49), { segment(32) })
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0, 'cas 7 : ticket de 49 caracteres refuse')
rendre(sb, 42, { segment(32) })
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0, 'cas 7 : ticket non chaine refuse')
rendre(sb, ticket, 'pas une table')
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0, 'cas 7 : segments non table refuses')
rendre(sb, ticket, {})
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0, 'cas 7 : clip vide refuse')

-- Cas 8 : un clip valide est retransmis, puis le repli ne joue plus.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
local valides = { segment(64), segment(96) }
rendre(sb, ticket, valides)
local video = evenements(sb, 'gf_killcam:playVideo')
T.equal(#video, 1, 'cas 8 : clip valide retransmis')
T.equal(video[1].cible, 1, 'cas 8 : lecture chez la victime')
T.equal(video[1].args[1], sb.env.Config.Video.Bps, 'cas 8 : debit latent du contrat')
T.equal(video[1].args[2], valides, 'cas 8 : segments transmis tels quels')
T.equal(video[1].args[3], 8000, 'cas 8 : duree de lecture transmise')
T.equal(video[1].args[4], 'Tueur', 'cas 8 : nom du tueur transmis')
local transfert8 = math.ceil((#valides[1] + #valides[2]) * 1000
    / sb.env.Config.Video.Bps) + 200
T.equal(sb.provided.RemainingMs(1),
    8000 + sb.env.Config.Video.EndMarginMs + transfert8,
    'cas 8 : Restants recalcule sur la lecture, sa marge de fin et le transfert')
sb:advance(sb.env.Config.Video.WaitMs + 1)
T.equal(#evenements(sb, 'gf_killcam:play'), 0, 'cas 8 : aucun repli apres un clip valide')
T.equal(#evenements(sb, 'gf_killcam:clipRequest'), 1, 'cas 8 : une seule demande de clip')

-- Cas 9 : ReplaySeconds est borne a 12 secondes (et a 3 au minimum).
sb = serveur()
sb.env.Config.ReplaySeconds = 30
jouer(sb)
T.equal(evenements(sb, 'gf_killcam:clipRequest')[1].args[2], 12000,
    'cas 9 : duree plafonnee a 12 secondes')
ticket = ticketDe(sb)
rendre(sb, ticket, { segment(64) })
T.equal(evenements(sb, 'gf_killcam:playVideo')[1].args[3], 12000,
    'cas 9 : lecture de 12 secondes')
local transfert9 = math.ceil(64 * 1000 / sb.env.Config.Video.Bps) + 200
T.equal(sb.provided.RemainingMs(1),
    12000 + sb.env.Config.Video.EndMarginMs + transfert9,
    'cas 9 : Restants sur 12 secondes, sa marge de fin et le transfert')

sb = serveur()
sb.env.Config.ReplaySeconds = 1
jouer(sb)
T.equal(evenements(sb, 'gf_killcam:clipRequest')[1].args[2], 3000,
    'cas 9 : duree plancher de 3 secondes')
T.equal(sb.provided.RemainingMs(1), 3000 + 2500, 'cas 9 : Restants sur 3 secondes')

-- Cas 10 : victime deconnectee pendant l'attente.
-- 10a : la victime n'est plus connue du serveur, le clip est refuse.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
sb.noms[1] = nil
rendre(sb, ticket, { segment(64) })
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0,
    'cas 10a : clip refuse si la victime n est plus connectee')
sb:advance(sb.env.Config.Video.WaitMs)
T.equal(#evenements(sb, 'gf_killcam:play'), 1,
    'cas 10a : le repli reste possible apres le refus')

-- 10b : playerDropped oublie l'attente, donc plus aucun repli.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
sb.env.source = 1
sb.events['playerDropped'][1]()
rendre(sb, ticket, { segment(64) })
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0,
    'cas 10b : attente oubliee apres la deconnexion')
sb:advance(sb.env.Config.Video.WaitMs + 1)
T.equal(#evenements(sb, 'gf_killcam:play'), 0,
    'cas 10b : aucun repli vers une victime partie')
T.equal(sb.provided.RemainingMs(1), 0, 'cas 10b : Restants efface a la deconnexion')

-- 10c : la deconnexion du tueur oublie aussi l'attente.
sb = serveur()
jouer(sb)
ticket = ticketDe(sb)
sb.env.source = 2
sb.events['playerDropped'][1]()
rendre(sb, ticket, { segment(64) }, 2)
T.equal(#evenements(sb, 'gf_killcam:playVideo'), 0,
    'cas 10c : attente oubliee quand le tueur part')
-- Le tueur ne peut plus rendre son clip : le repli part tout de suite, sans
-- attendre l'echeance du ticket.
local replis = evenements(sb, 'gf_killcam:play')
T.equal(#replis, 1, 'cas 10c : repli immediat au depart du tueur')
T.equal(replis[1].cible, 1, 'cas 10c : repli destine a la victime')
T.equal(sb.provided.RemainingMs(1), 8000 + 300,
    'cas 10c : attente ramenee a la duree du repli')
sb:advance(sb.env.Config.Video.WaitMs + 1)
T.equal(#evenements(sb, 'gf_killcam:play'), 1,
    'cas 10c : aucun second repli apres le depart du tueur')

-- Cas 11 : Config.Video.Enabled = false, la killcam de donnees reste seule.
sb = serveur()
sb.env.Config.Video.Enabled = false
jouer(sb)
T.equal(#evenements(sb, 'gf_killcam:clipRequest'), 0,
    'cas 11 : aucune demande de clip quand la video est desactivee')
local immediat = evenements(sb, 'gf_killcam:play')
T.equal(#immediat, 1, 'cas 11 : repli immediat sans attente')
T.equal(immediat[1].cible, 1, 'cas 11 : repli destine a la victime')
T.equal(sb.provided.RemainingMs(1), 8000,
    'cas 11 : aucune marge de transfert quand la video est desactivee')
T.equal(#sb.timeouts, 0,
    'cas 11 : aucun timeout arme quand la video est desactivee')

-- ------------------------------------------------ Serveur : heure du serveur

-- Cas 11 bis : base = os.time() * 1000 - GetGameTimer() au chargement.
sb = serveur()
sb:advance(1234)
T.equal(#evenements(sb, 'gf_killcam:heure'), 0,
    'cas 11 bis : aucune reponse sans demande')
demanderHeure(sb, 1)
local heures = evenements(sb, 'gf_killcam:heure')
T.equal(#heures, 1, 'cas 11 bis : une reponse a la demande')
T.equal(heures[1].cible, 1, 'cas 11 bis : reponse au seul demandeur')
T.equal(heures[1].args[1], BASE_HEURE + 1234,
    'cas 11 bis : heure = base + GetGameTimer')

-- Cas 11 ter : une reponse par joueur toutes les 5000 ms, et un refus ne
-- repousse pas l'echeance (4999 ms refuse, 5000 ms accepte).
sb:advance(4999)
demanderHeure(sb, 1)
T.equal(#evenements(sb, 'gf_killcam:heure'), 1,
    'cas 11 ter : demande a 4999 ms refusee')
sb:advance(1)
demanderHeure(sb, 1)
heures = evenements(sb, 'gf_killcam:heure')
T.equal(#heures, 2, 'cas 11 ter : demande a 5000 ms acceptee')
T.equal(heures[2].args[1], BASE_HEURE + 6234,
    'cas 11 ter : heure de la seconde reponse')

-- Cas 11 quater : sources invalides, sans nom de joueur, sans reponse.
sb = serveur()
demanderHeure(sb, 0)
demanderHeure(sb, -1)
demanderHeure(sb, '1')
sb.noms[3] = nil
demanderHeure(sb, 3)
T.equal(#evenements(sb, 'gf_killcam:heure'), 0,
    'cas 11 quater : sources invalides ignorees')

-- Cas 11 quinquies : video desactivee, le serveur ne repond pas.
sb = serveur()
sb.env.Config.Video.Enabled = false
demanderHeure(sb, 1)
T.equal(#evenements(sb, 'gf_killcam:heure'), 0,
    'cas 11 quinquies : aucune reponse quand la video est coupee')
sb.env.Config.Video.Enabled = true

-- ---------------------------------------------------------------- Client

-- Faux client : etat d'enregistrement pilotable (mode, vie) et traces NUI.
local function client()
    local etat = { mort = false }
    local latents = {}
    local calques = {}
    local etatHud = {
        hud = { title = 'HUD sentinelle' },
        vitals = { health = 100, armour = 0 },
    }

    local sb = F.sandbox({
        resource = 'gf_killcam',
        globals = {
            joaat = function() return 1 end,
            LocalPlayer = { state = { gf_mode = 'attack' } },
            PlayerId = function() return 1 end,
            GetPlayerName = function(id) return id == 1 and 'Tueur' or ('Joueur' .. id) end,
            GetPlayerServerId = function(id) return id == 1 and 7 or id end,
            PlayerPedId = function() return 1 end,
            IsEntityDead = function() return etat.mort end,
            TriggerLatentServerEvent = function(nom, bps, ...)
                latents[#latents + 1] = { nom = nom, bps = bps, args = { ... } }
            end,
            -- Pile de calques gf_ui et etat du HUD partage avec la capture.
            exports = {
                gf_ui = {
                    PushLayer = function(_, nom) calques[#calques + 1] = 'push:' .. nom end,
                    PopLayer = function(_, nom) calques[#calques + 1] = 'pop:' .. nom end,
                    GetHudState = function() return etatHud end,
                },
            },
        },
    })

    -- Ordre du manifeste : record, capture, replay. Flux vidéo testé : activé,
    -- quelle que soit la valeur par défaut de config.lua.
    sb:load(RESSOURCE .. 'config.lua')
    sb.env.Config.Video.Enabled = true
    for _, fichier in ipairs({ 'record.lua', 'capture.lua', 'replay.lua' }) do
        sb:load(RESSOURCE .. fichier)
    end

    sb.etat = etat
    sb.latents = latents
    sb.calques = calques
    sb.etatHud = etatHud
    return sb
end

local cl = client()

-- Cas 12 : init envoye au chargement, puis a nouveau sur killcamReady.
T.deepEqual(cl.nuiMessages[1], {
    action = 'init',
    config = {
        width = 854, height = 480, fps = 30, bitrate = 1000000,
        ringMs = 30000, maxClipChars = 4 * 1024 * 1024,
    },
}, 'cas 12 : init du contrat au chargement')
local reponse = cl:nuiCall('killcamReady', {})
T.deepEqual(reponse, { ok = true }, 'cas 12 : killcamReady repond ok')
T.equal(#cl.nuiMessages, 2, 'cas 12 : init renvoye sur killcamReady')
T.equal(cl.nuiMessages[2].action, 'init', 'cas 12 : second init')

-- Cas 13 : ordres start/stop envoyes uniquement au changement d'etat. Chaque
-- start est precede de l'identite du joueur et de l'etat du HUD gf_ui.
T.equal(#cl.threads, 2, 'cas 13 : un thread par fichier client (record, capture)')
local thread = 2
vider(cl)

cl:runThread(thread)
T.deepEqual(actions(cl), { 'identite', 'hudEtat', 'start' },
    'cas 13 : identite, hudEtat puis start au retour en vie')
T.deepEqual(cl.nuiMessages[1], { action = 'identite', nom = 'Tueur', id = 7 },
    'cas 13 : identite du joueur avant le start')
T.deepEqual(cl.nuiMessages[2], { action = 'hudEtat', etat = cl.etatHud },
    'cas 13 : etat du HUD gf_ui avant le start')

cl:runThread(thread)
T.deepEqual(actions(cl), { 'identite', 'hudEtat', 'start' },
    'cas 13 : start non repete')

cl.env.LocalPlayer.state.gf_mode = nil
cl:runThread(thread)
T.deepEqual(actions(cl), { 'identite', 'hudEtat', 'start', 'stop' },
    'cas 13 : stop hors mode')

cl.env.LocalPlayer.state.gf_mode = 'redzone'
cl:runThread(thread)
T.deepEqual(actions(cl), { 'identite', 'hudEtat', 'start', 'stop', 'identite', 'hudEtat', 'start' },
    'cas 13 : start au retour en jeu')

cl.env.LocalPlayer.state.gf_mode = 'attack'
cl:runThread(thread)
T.deepEqual(actions(cl), {
    'identite', 'hudEtat', 'start', 'stop', 'identite', 'hudEtat', 'start',
    'stop', 'identite', 'hudEtat', 'start',
}, 'cas 13 : anneau vide quand le mode change')

cl.etat.mort = true
cl:runThread(thread)
T.deepEqual(actions(cl), {
    'identite', 'hudEtat', 'start', 'stop', 'identite', 'hudEtat', 'start',
    'stop', 'identite', 'hudEtat', 'start', 'stop',
}, 'cas 13 : stop a la mort')

cl.etat.mort = false
cl:runThread(thread)
T.deepEqual(actions(cl), {
    'identite', 'hudEtat', 'start', 'stop', 'identite', 'hudEtat', 'start',
    'stop', 'identite', 'hudEtat', 'start', 'stop', 'identite', 'hudEtat', 'start',
}, 'cas 13 : start au retour apres la mort')

-- Cas 13 bis : la page (re)charge pendant la capture, par exemple apres un
-- restart. Le premier start est parti avant qu'elle existe : il repart.
vider(cl)
cl:nuiCall('killcamReady', {})
cl:runThread(thread)
T.deepEqual(actions(cl), { 'init', 'identite', 'hudEtat', 'start' },
    'cas 13 bis : killcamReady relance la capture')
cl:runThread(thread)
T.deepEqual(actions(cl), { 'init', 'identite', 'hudEtat', 'start' },
    'cas 13 bis : une seule fois')

-- Cas 14 : clipRequest refuse les tickets invalides, accepte les autres.
vider(cl)
cl:emit('gf_killcam:clipRequest', 7, 8000)
T.equal(#cl.nuiMessages, 0, 'cas 14 : ticket non chaine refuse')
cl:emit('gf_killcam:clipRequest', string.rep('k', 49), 8000)
T.equal(#cl.nuiMessages, 0, 'cas 14 : ticket trop long refuse')

cl:emit('gf_killcam:clipRequest', 'k1-abc', 8000)
T.deepEqual(cl.nuiMessages[1], {
    action = 'clip', ticket = 'k1-abc', durationMs = 8000,
}, 'cas 14 : clip demande a la page')

-- Cas 15 : un ticket qui n'est pas en attente est ignore, callback compris.
local cb = cl:nuiCall('killcamClip',
    { ticket = 'inconnu', ok = true, segments = { segment(32) } })
T.deepEqual(cb, { ok = true }, 'cas 15 : killcamClip repond toujours ok')
T.equal(#cl.latents, 0, 'cas 15 : ticket inconnu ignore')

-- Cas 16 : un clip rendu sans succes n'est pas transmis.
cl:emit('gf_killcam:clipRequest', 'k2-abc', 8000)
cl:nuiCall('killcamClip', { ticket = 'k2-abc', ok = false, reason = 'encodeur' })
T.equal(#cl.latents, 0, 'cas 16 : echec de capture non transmis')

-- Cas 17 : un ticket expire avant l'arrivee du clip est ignore.
cl:emit('gf_killcam:clipRequest', 'k3-abc', 8000)
cl:advance(cl.env.Config.Video.WaitMs + 1)
cl:nuiCall('killcamClip', { ticket = 'k3-abc', ok = true, segments = { segment(32) } })
T.equal(#cl.latents, 0, 'cas 17 : ticket expire ignore')

-- Cas 18 : un clip valide part en latent, le ticket est oublie.
local segments = { segment(64), segment(96) }
cl:emit('gf_killcam:clipRequest', 'k4-abc', 8000)
cb = cl:nuiCall('killcamClip', { ticket = 'k4-abc', ok = true, segments = segments })
T.deepEqual(cb, { ok = true }, 'cas 18 : killcamClip repond ok')
T.equal(#cl.latents, 1, 'cas 18 : clip transmis au serveur')
T.equal(cl.latents[1].nom, 'gf_killcam:clip', 'cas 18 : evenement latent du contrat')
T.equal(cl.latents[1].bps, cl.env.Config.Video.Bps, 'cas 18 : debit latent du contrat')
T.equal(cl.latents[1].args[1], 'k4-abc', 'cas 18 : ticket transmis')
T.equal(cl.latents[1].args[2], segments, 'cas 18 : segments transmis')
cl:nuiCall('killcamClip', { ticket = 'k4-abc', ok = true, segments = segments })
T.equal(#cl.latents, 1, 'cas 18 : ticket oublie apres transmission')

-- Cas 19 : fermeture de la lecture video par la page.
vider(cl)
local rep = cl:nuiCall('killcamEnded', {})
T.deepEqual(rep, { ok = true }, 'cas 19 : killcamEnded repond ok')
T.deepEqual(cl.focus, { false, false }, 'cas 19 : focus rendu sur killcamEnded')
T.deepEqual(actions(cl), { 'close' }, 'cas 19 : close envoye sur killcamEnded')
T.deepEqual(cl.calques, {}, 'cas 19 : aucun calque empile hors lecture')

vider(cl)
cl:nuiCall('killcamSkip', {})
T.deepEqual(cl.focus, { false, false }, 'cas 19 : focus rendu sur killcamSkip')
T.deepEqual(actions(cl), { 'close' }, 'cas 19 : close envoye sur killcamSkip')

vider(cl)
cl:nuiCall('killcamError', { reason = 'decode' })
T.deepEqual(cl.focus, { false, false }, 'cas 19 : focus rendu sur killcamError')
T.deepEqual(actions(cl), { 'close' }, 'cas 19 : close envoye sur killcamError')

-- Un incident de capture ne ferme aucune lecture et ne touche pas au focus.
vider(cl)
cl:nuiCall('captureError', { reason = 'hud : dessin impossible' })
T.deepEqual(actions(cl), {}, 'captureError : aucun message a la page')
T.equal(#cl.focusCalls, 0, 'captureError : focus intact')

-- Cas 20 : playVideo ferme le rejeu, prend le focus, puis le rend.
local arrets = 0
cl.env.GFKillcamReplay.stop = function() arrets = arrets + 1 end
vider(cl)
local lecture = { segment(64) }
cl:emit('gf_killcam:playVideo', lecture, 8000, 'Tueur')
T.equal(arrets, 1, 'cas 20 : rejeu de donnees arrete avant la video')
T.deepEqual(cl.focusCalls[1], { true, true }, 'cas 20 : focus et curseur pris pour la video')
T.deepEqual(cl.nuiMessages[1], {
    action = 'play',
    segments = lecture,
    durationMs = 8000,
    killerName = 'Tueur',
}, 'cas 20 : lecture video demandee a la page')
T.deepEqual(cl.calques, { 'push:gf_killcam' }, 'cas 20 : calque NUI empile pendant la lecture')
cl:advance(8000 + cl.env.Config.Video.EndMarginMs)
T.deepEqual(cl.focus, { false, false }, 'cas 20 : focus rendu par le delai de securite')
T.deepEqual(cl.calques, { 'push:gf_killcam', 'pop:gf_killcam' },
    'cas 20 : calque NUI retire au delai de securite')

-- Cas 21 : une lecture fermee par la page desarme le delai de securite.
vider(cl)
cl:emit('gf_killcam:playVideo', lecture, 8000, 'Tueur')
cl:nuiCall('killcamEnded', {})
local appels = #cl.focusCalls
cl:advance(8000 + cl.env.Config.Video.EndMarginMs)
T.equal(#cl.focusCalls, appels,
    'cas 21 : delai de securite inactif apres fermeture par la page')

-- Cas 21 bis : le delai de securite suit Config.Video.EndMarginMs, pas une
-- constante recopiee dans capture.lua.
vider(cl)
local marge = cl.env.Config.Video.EndMarginMs
cl.env.Config.Video.EndMarginMs = 4500
cl:emit('gf_killcam:playVideo', lecture, 8000, 'Tueur')
cl:advance(8000 + 4499)
T.deepEqual(cl.focus, { true, true }, 'cas 21 bis : page gardee avant la marge')
cl:advance(2)
T.deepEqual(cl.focus, { false, false }, 'cas 21 bis : marge lue dans la config')
cl.env.Config.Video.EndMarginMs = marge

-- Cas 22 : une lecture incomplete est ignoree.
vider(cl)
arrets = 0
cl:emit('gf_killcam:playVideo', nil, 8000, 'Tueur')
T.equal(arrets, 0, 'cas 22 : pas d arret du rejeu sans segments')
T.equal(#cl.nuiMessages, 0, 'cas 22 : aucune lecture demandee sans segments')
T.equal(#cl.focusCalls, 0, 'cas 22 : focus non pris sans segments')

-- Cas 23 : relais gf_ui:hudMessage, coupe avec la video.
local relaisClient = client()
relaisClient.env.Config.Video.Enabled = false
vider(relaisClient)
local messageHud = { type = 'hud', data = { title = 'Relais' } }
relaisClient:emit('gf_ui:hudMessage', messageHud)
T.equal(#relaisClient.nuiMessages, 0,
    'cas 23 : relais ignore quand la video est coupee')

relaisClient.env.Config.Video.Enabled = true
relaisClient:emit('gf_ui:hudMessage', messageHud)
T.equal(#relaisClient.nuiMessages, 1, 'cas 23 : relais envoye quand la video est active')
T.deepEqual(relaisClient.nuiMessages[1], { action = 'hud', message = messageHud },
    'cas 23 : message du relais transmis a la page')
relaisClient:emit('gf_ui:hudMessage', 'pas une table')
T.equal(#relaisClient.nuiMessages, 1, 'cas 23 : message non table ignore')

-- Cas 24 : un export GetHudState en echec ou non table donne un etat vide,
-- et le start part quand meme.
local sansExport = client()
vider(sansExport)
sansExport.env.exports.gf_ui.GetHudState = function() error('export indisponible') end
sansExport:runThread(thread)
T.deepEqual(actions(sansExport), { 'identite', 'hudEtat', 'start' },
    'cas 24 : start malgre un export en echec')
T.deepEqual(sansExport.nuiMessages[2], { action = 'hudEtat', etat = {} },
    'cas 24 : etat vide apres une erreur')

local etatInvalide = client()
vider(etatInvalide)
etatInvalide.env.exports.gf_ui.GetHudState = function() return 'pas une table' end
etatInvalide:runThread(thread)
T.deepEqual(etatInvalide.nuiMessages[2], { action = 'hudEtat', etat = {} },
    'cas 24 : etat vide quand l export ne rend pas une table')

-- Cas 25 : une reponse d'heure sans demande en attente est ignoree.
local sansDemande = client()
vider(sansDemande)
sansDemande:emit('gf_killcam:heure', BASE_HEURE)
T.equal(#sansDemande.nuiMessages, 0,
    'cas 25 : heure ignoree sans demande en attente')

-- Cas 26 : l'heure recue est corrigee de la moitie de l'aller-retour.
local avecHeure = client()
vider(avecHeure)
avecHeure:runThread(thread)
T.equal(#evenements(avecHeure, 'gf_killcam:heure'), 1,
    'cas 26 : une demande d heure au start')
T.deepEqual(actions(avecHeure), { 'identite', 'hudEtat', 'start' },
    'cas 26 : preparation puis start')
avecHeure:advance(101)
avecHeure:emit('gf_killcam:heure', BASE_HEURE)
T.equal(#avecHeure.nuiMessages, 4, 'cas 26 : horloge envoyee a la page')
T.deepEqual(avecHeure.nuiMessages[4], { action = 'horloge', epochMs = BASE_HEURE + 50 },
    'cas 26 : moitie de l aller-retour arrondie vers le bas')
T.equal(#evenements(avecHeure, 'gf_killcam:heure'), 1,
    'cas 26 : demande initiale envoyee une seule fois')
avecHeure:emit('gf_killcam:heure', BASE_HEURE + 1000)
T.equal(#avecHeure.nuiMessages, 4, 'cas 26 : seconde reponse ignoree sans demande')

-- Cas 27 : la boucle redemande l'heure une fois par ClockMs, pas avant.
local boucle = client()
vider(boucle)
boucle:runThread(thread)
T.equal(#evenements(boucle, 'gf_killcam:heure'), 1,
    'cas 27 : une demande au start')
boucle:advance(59999)
boucle:runThread(thread)
T.equal(#evenements(boucle, 'gf_killcam:heure'), 1,
    'cas 27 : aucune demande avant ClockMs')
boucle:advance(1)
boucle:runThread(thread)
T.equal(#evenements(boucle, 'gf_killcam:heure'), 2,
    'cas 27 : une demande a ClockMs')
boucle:runThread(thread)
T.equal(#evenements(boucle, 'gf_killcam:heure'), 2,
    'cas 27 : pas de double demande')
boucle:advance(59999)
boucle:runThread(thread)
T.equal(#evenements(boucle, 'gf_killcam:heure'), 2,
    'cas 27 : rien avant le second ClockMs')
boucle:advance(1)
boucle:runThread(thread)
T.equal(#evenements(boucle, 'gf_killcam:heure'), 3,
    'cas 27 : une demande au second ClockMs')

-- Cas 28 : aucune demande quand la video est coupee ou la capture interdite.
local coupee = client()
coupee.env.Config.Video.Enabled = false
vider(coupee)
coupee:runThread(thread)
T.equal(#evenements(coupee, 'gf_killcam:heure'), 0,
    'cas 28 : aucune demande quand la video est coupee')
T.deepEqual(actions(coupee), {}, 'cas 28 : aucun ordre quand la video est coupee')
coupee:advance(60000)
coupee:runThread(thread)
T.equal(#evenements(coupee, 'gf_killcam:heure'), 0,
    'cas 28 : aucune demande periodique quand la video est coupee')
coupee.env.Config.Video.Enabled = true

local horsMode = client()
horsMode.env.LocalPlayer.state.gf_mode = 'lobby'
vider(horsMode)
horsMode:runThread(thread)
T.equal(#evenements(horsMode, 'gf_killcam:heure'), 0,
    'cas 28 : aucune demande quand la capture est interdite')
T.deepEqual(actions(horsMode), {}, 'cas 28 : aucun ordre hors capture')

T.finish('killcam video')
