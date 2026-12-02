-- =============================================================================
--  gf_killcam - CONFIGURATION partagée (client et serveur)
--  Toutes les durées sont en millisecondes sauf BufferSeconds et
--  ReplaySeconds, exprimés en secondes. OthersRadius est en mètres.
-- =============================================================================

Config = {}

-- Activer ou désactiver complètement l'enregistrement et la lecture de la killcam.
Config.Enabled = true

-- Durée du tampon serveur conservé pour chaque joueur (en secondes).
-- Doit couvrir au moins ReplaySeconds.
Config.BufferSeconds = 30

-- Durée du clip rejoué à la victime après sa mort (en secondes).
Config.ReplaySeconds = 8

-- Intervalle entre deux échantillons enregistrés par le client (en millisecondes).
Config.SampleMs = 100

-- Intervalle entre deux envois au serveur (en millisecondes).
-- Un lot contient au plus 15 échantillons, soit 1500 ms à 100 ms par échantillon ;
-- avec 1000 ms par défaut, chaque lot tient dans la limite du contrat.
Config.BatchMs = 1000

-- Nombre maximum de joueurs proches inclus dans le clip en plus du tueur et de la victime.
Config.MaxOthers = 6

-- Distance maximale (en mètres) entre le tueur et un autre joueur pour l'inclure
-- dans `others`.
Config.OthersRadius = 120.0

-- Modes de jeu dans lesquels l'enregistrement est actif.
-- La clé doit correspondre à LocalPlayer.state.gf_mode côté client.
Config.Modes = {
    attack = true,   -- Attaque : mode principal de prise de zone
    redzone = true,  -- Redzone : chacun pour soi autour d'une zone fixe
}

-- =============================================================================
--  Killcam video : la victime revoit les dernieres secondes du point de vue du
--  tueur, encodees par la page NUI du tueur. Le rejeu de donnees ci-dessus
--  reste le repli quand le clip video n'arrive pas a temps.
--  Durees en millisecondes, sauf Width/Height (pixels), Fps (images par
--  seconde), Bitrate (bits par seconde) et Bps (octets par seconde).
-- =============================================================================
Config.Video = {
    -- Active la capture video et la lecture du clip ; desactivee, seule la
    -- killcam de donnees est utilisee. Coupee : l'encodage du clip chez le
    -- tueur faisait planter son jeu au moment du kill (docs/killcam.md).
    Enabled = false,
    -- Resolution de capture transmise a la page NUI.
    Width = 854,
    Height = 480,
    -- Encodeur : images par seconde et debit vise.
    Fps = 30,
    Bitrate = 1000000,
    -- Anneau conserve par la page (dernieres secondes).
    RingMs = 30000,
    -- Intervalle entre deux demandes de l'heure du serveur (horloge incrustee).
    ClockMs = 60000,
    -- Delai laisse au tueur pour rendre son clip, puis marge ajoutee a
    -- l'attente de reapparition de la victime.
    WaitMs = 2500,
    MarginMs = 2500,
    -- Duree ou la page de lecture garde le focus apres la fin annoncee du clip :
    -- la victime ne reapparait pas sous une page NUI encore ouverte.
    EndMarginMs = 3000,
    -- Plafond total du clip en caracteres base64, et debit du transfert latent
    -- en octets par seconde (3e argument de TriggerLatentClientEvent).
    MaxClipChars = 4 * 1024 * 1024,
    Bps = 2 * 1024 * 1024,
}
