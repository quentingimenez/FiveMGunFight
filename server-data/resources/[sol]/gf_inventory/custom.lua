-- =============================================================================
--  gf_inventory - CUSTOM DE VOITURE (module serveur pur)
--  Sessions du menu CUSTOM : qui peut l'ouvrir, dans quel monde, et ce qui se
--  passe à la fermeture. Aucun monde n'est mémorisé : à la fermeture, le joueur
--  est replacé d'après son mode et son escouade du moment.
--  `deps` (natives et exports, fournis par server.lua) :
--    mode(src)            mode actuel du joueur, nil s'il n'en a pas
--    placer(src, monde)   entre dans le monde privé
--    replacer(src)        retour dans le monde du lobby
--  Testé par tests/lua/custom_monde_test.lua.
-- =============================================================================

GFInventaireCustom = {}

-- Monde privé = MONDE_PRIVE + id du joueur. Loin au-dessus des mondes du lobby
-- (1000 + numéro d'escouade, qui monte jusqu'au redémarrage du serveur).
local MONDE_PRIVE = 1000000

function GFInventaireCustom.new(deps)
    local sessions = {} -- [src] = modèle ouvert
    local M = {}

    --- Ouvre le menu : seulement au lobby. Ne rend jamais la main entre la
    --- vérification du mode et le changement de monde.
    function M.ouvrir(src, modele)
        if deps.mode(src) ~= 'lobby' then return false end
        sessions[src] = modele
        deps.placer(src, MONDE_PRIVE + src)
        return true
    end

    --- Voiture ouverte dans le menu de ce joueur, ou nil.
    function M.modele(src) return sessions[src] end

    --- Changement de mode ou départ : la session disparaît, le monde ne bouge pas.
    function M.oublier(src) sessions[src] = nil end

    --- Menu fermé : retour au monde du lobby, sauf si le joueur n'y est plus.
    function M.fermer(src)
        if not sessions[src] then return end
        sessions[src] = nil
        if deps.mode(src) == 'lobby' then deps.replacer(src) end
    end

    function M.fermerTout()
        for src in pairs(sessions) do M.fermer(src) end
    end

    return M
end
