-- =============================================================================
--  Base des personnages du lobby (gf_lobby/characters.lua) pour les tests qui
--  ne la testent pas : import déjà fait, aucune ligne, réponse immédiate.
--  Les pannes sont testées dans lobby_characters_test.lua. Les personnages sont
--  encodés puis relus : le test doit aussi fournir un vrai json (M.json).
-- =============================================================================

local M = { json = require('json') }

M.MySQL = {
    query = function(sql, _params, cb)
        cb(sql:find('gf_character_imports', 1, true) and { { source = 'fait' } } or {})
    end,
}

M.gf_db = { Pret = function() return true end }

-- Charge un script serveur du lobby ; l'attente de la base finit aussitôt.
function M.charger(sb, chemin)
    local avant = #sb.threads
    sb:load(chemin)
    if chemin:find('/characters.lua', 1, true) then sb:runThread(avant + 1) end
end

return M
