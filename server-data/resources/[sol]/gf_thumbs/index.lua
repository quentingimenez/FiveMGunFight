-- =============================================================================
--  gf_thumbs - LISTE DES PHOTOS LIVRÉES (module pur, partagé)
--  Au démarrage, le serveur liste les photos présentes dans thumbs/<famille>/
--  et les publie (GlobalState.gf_thumbs_fichiers). Ce sont celles que le jeu
--  télécharge avec la ressource : le client donne alors leur adresse
--  https://cfx-nui-gf_thumbs/... sans relire chaque PNG pour savoir s'il existe.
--  Testé par tests/lua/thumbs_index_test.lua.
-- =============================================================================

ThumbsIndex = {}

--- Lignes de « ls -1 » -> { [id] = true } pour les fichiers <id>.png valides.
function ThumbsIndex.depuisListe(lignes)
    local index = {}
    for _, ligne in ipairs(lignes or {}) do
        local id = type(ligne) == 'string' and ligne:match('^([%w_]+)%.png$')
        if id and #id <= 64 then index[id] = true end
    end
    return index
end

--- true : photo livrée avec la ressource ; false : absente au démarrage ;
--- nil : pas de liste pour cette famille (ancienne vérification par lecture).
function ThumbsIndex.livree(publie, kind, id)
    if type(publie) ~= 'table' or type(publie[kind]) ~= 'table' then return nil end
    return publie[kind][id] == true
end
