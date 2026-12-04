-- =============================================================================
--  gf_admin - DROITS DU PANNEAU (serveur)
--  Droits envoyés à la NUI (gf_admin:data) pour cacher ce qui n'est pas permis, et
--  rôle affiché de chaque joueur. Le serveur reste seul juge : chaque action est
--  revérifiée à son arrivée par gf_core (Peut). Aucun identifiant n'est renvoyé.
-- =============================================================================

local core = exports.gf_core

GfDroitsAdmin = {}

-- Rôle affiché d'un joueur (helper, moderateur, admin, fondateur ou joueur).
-- Clé envoyée à la NUI -> droit demandé à gf_core (Peut). Chaque clé couvre un bouton
-- ou un onglet du panneau ; un droit absent est caché, jamais affiché par défaut.
local ACTIONS_DROITS = {
    ban = 'ban', unban = 'unban', mp = 'mp', role = 'role',
    bansVoir = 'bans.voir', journalVoir = 'journal.voir', journalEffacer = 'journal.effacer',
    kick = 'kick', ['goto'] = 'goto', bring = 'bring', soin = 'soin', freeze = 'freeze',
    spectate = 'spectate', screen = 'screen', resetchar = 'resetchar',
    donArme = 'don.arme', donVoiture = 'don.voiture', donTrefles = 'don.trefles',
    setmode = 'setmode', setteam = 'setteam', annonce = 'annonce', partie = 'partie',
    killcams = 'killcams',
}

-- Droits du panneau, envoyés à la NUI pour cacher ce qui n'est pas permis.
-- Le serveur reste seul juge : chaque action est revérifiée à l'arrivée.
function GfDroitsAdmin.droitsDe(src)
    local function ouvert(action)
        local ok, permis = pcall(function() return core:Peut(src, action) end)
        return ok and permis == true
    end
    local droits = {}
    for cle, action in pairs(ACTIONS_DROITS) do droits[cle] = ouvert(action) end
    return droits
end
