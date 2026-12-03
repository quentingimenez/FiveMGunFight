-- =============================================================================
--  gf_killcam - CONFIGURATION partagée (client et serveur)
--  Durées en millisecondes, sauf ReplaySeconds (secondes). Débits en octets par
--  seconde. Tailles de morceaux en caractères base64.
-- =============================================================================

Config = {}

-- Active ou désactive complètement la killcam.
Config.Enabled = true

-- Durée du clip vidéo demandé au tueur (en secondes). Bornée à 3..12 par le serveur.
Config.ReplaySeconds = 8

-- Modes de jeu dans lesquels la killcam est active.
-- La clé doit correspondre à LocalPlayer.state.gf_mode côté client.
Config.Modes = {
    attack = true,   -- Attaque : mode principal de prise de zone
    redzone = true,  -- Redzone : chacun pour soi autour d'une zone fixe
}

-- =============================================================================
--  Killcam vidéo : la victime revoit la vraie vidéo de l'écran de son tueur.
--  Le tueur encode en continu l'anneau de ses dernières secondes ; au kill, le
--  serveur lui demande le clip, qu'il envoie par morceaux et que le serveur
--  relaie à la victime. Si la vidéo n'arrive pas à temps, il n'y a pas de
--  killcam de repli : la victime réapparaît normalement.
-- =============================================================================
Config.Video = {
    -- Coupée : aucun ticket, aucune capture, aucune attente de la victime.
    Enabled = true,
    -- Capture : résolution, images par seconde et débit visé de l'encodeur.
    Width = 854,
    Height = 480,
    Fps = 30,
    Bitrate = 600000,               -- bit/s (≈ 600 Ko pour 8 s)
    -- Anneau conservé par la page (dernières secondes).
    RingMs = 30000,
    -- Intervalle entre deux demandes de l'heure du serveur (horloge incrustée).
    ClockMs = 60000,
    -- Morceaux : taille maximale d'un morceau, nombre maximal, plafond du clip.
    PartChars = 65536,              -- caractères base64 par morceau
    MaxParts = 32,                  -- donc clip de 2 Mi caractères au plus
    MaxClipChars = 2 * 1024 * 1024,
    -- Débits des transferts latents, en octets par seconde.
    UploadBps = 256000,             -- tueur vers serveur (3e argument de TriggerLatentServerEvent)
    ForwardBps = 256000,            -- serveur vers victime ou admin
    -- Délai maximal pour recevoir tout le clip du tueur, depuis le kill.
    WaitMs = 7000,
    -- Focus NUI gardé après la fin annoncée du clip : la victime ne réapparaît
    -- pas sous une page encore ouverte.
    EndMarginMs = 3000,
    -- Conservation en RAM, pour les admins uniquement.
    KeepMs = 10 * 60 * 1000,        -- dix minutes, puis effacement
    MaxClips = 100,                 -- au-delà, le plus ancien est effacé
    MaxStoreChars = 64 * 1024 * 1024, -- plafond mémoire total (caractères), le plus ancien part d'abord
}
