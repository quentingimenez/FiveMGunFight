-- =============================================================================
--  gf_lobby - REGROUPEMENT DES DIFFUSIONS (module pur)
--  Dit quand envoyer : au plus un envoi par intervalle, et toujours un envoi
--  après le dernier changement. Le contenu est lu au moment de l'envoi : aucun
--  changement n'est perdu. Aucune native, l'heure est passée en paramètre.
-- =============================================================================

-- luacheck: globals LobbyDiffusion
LobbyDiffusion = {}

local D = LobbyDiffusion

function D.nouveau(intervalleMs)
    return { intervalle = intervalleMs, programme = false, dernier = nil }
end

-- Un changement vient d'avoir lieu. Renvoie le délai (ms) avant l'envoi, ou nil
-- si un envoi déjà programmé le portera.
function D.demander(d, maintenant)
    if d.programme then return nil end
    d.programme = true
    if not d.dernier then return 0 end
    local ecoule = maintenant - d.dernier
    -- Une horloge qui recule (GetGameTimer reboucle) ne doit jamais faire attendre.
    if ecoule < 0 or ecoule >= d.intervalle then return 0 end
    return d.intervalle - ecoule
end

-- L'envoi part. À appeler avant d'envoyer : une erreur pendant l'envoi ne doit
-- pas bloquer les suivants.
function D.partir(d, maintenant)
    d.programme = false
    d.dernier = maintenant
end
