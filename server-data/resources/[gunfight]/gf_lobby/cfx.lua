-- =============================================================================
--  gf_lobby - PROFIL CFX.RE (règles pures, sans natif FiveM)
--  Le serveur lit l'identifiant `fivem:` du joueur (son compte Cfx.re, qui est
--  aussi son compte du forum), demande sa carte publique au forum
--  (user-cards.json) et n'en garde que des valeurs vérifiées : photo, pseudo,
--  date d'inscription, titre. Utilisé par cfx_serveur.lua ; testé par
--  tests/lua/lobby_cfx_test.lua.
-- =============================================================================

GFLobbyCfx = {}

GFLobbyCfx.FORUM = 'https://forum.cfx.re'
GFLobbyCfx.TAILLE = 120          -- px : photo carrée affichée jusqu'à 64 px, nette en 4K
GFLobbyCfx.MAX_PAR_REQUETE = 50

--- Identifiant Cfx.re (nombre) tiré de la liste GetPlayerIdentifiers, ou nil.
function GFLobbyCfx.idCfx(identifiants)
    for _, identifiant in ipairs(type(identifiants) == 'table' and identifiants or {}) do
        local id = type(identifiant) == 'string' and identifiant:match('^fivem:(%d+)$')
        if id then return tonumber(id) end
    end
    return nil
end

--- URL de la carte publique de ces comptes (ids uniques, MAX_PAR_REQUETE au plus).
function GFLobbyCfx.urlCartes(ids)
    local vus, liste = {}, {}
    for _, id in ipairs(type(ids) == 'table' and ids or {}) do
        id = math.tointeger(tonumber(id))
        if id and id > 0 and not vus[id] and #liste < GFLobbyCfx.MAX_PAR_REQUETE then
            vus[id] = true
            liste[#liste + 1] = tostring(id)
        end
    end
    if #liste == 0 then return nil end
    return GFLobbyCfx.FORUM .. '/user-cards.json?user_ids=' .. table.concat(liste, ',')
end

--- Photo : modèle du forum (`/user_avatar/...` ou `/letter_avatar_proxy/...`,
--- avec `{size}`) -> URL https du forum, ou nil si le modèle est douteux.
function GFLobbyCfx.avatarUrl(modele)
    if type(modele) ~= 'string' or #modele > 200 then return nil end
    if not (modele:find('^/user_avatar/') or modele:find('^/letter_avatar_proxy/')) then return nil end
    if modele:find('%.%.') then return nil end
    local chemin = modele:gsub('{size}', tostring(GFLobbyCfx.TAILLE))
    if not chemin:match('^[%w%._%-/]+$') then return nil end
    return GFLobbyCfx.FORUM .. chemin
end

local function texteSur(valeur, max)
    if type(valeur) ~= 'string' or valeur == '' or #valeur > max then return nil end
    if valeur:find('[%c<>"]') then return nil end
    return valeur
end

--- Réponse décodée de user-cards.json -> { [idCfx] = profil }.
--- profil = { avatar, pseudo, depuis (AAAA-MM-JJ), titre }, chaque champ vérifié.
function GFLobbyCfx.lireCartes(donnees)
    local profils = {}
    local users = type(donnees) == 'table' and donnees.users
    if type(users) ~= 'table' then return profils end
    for _, carte in ipairs(users) do
        local id = type(carte) == 'table' and math.tointeger(tonumber(carte.id))
        if id and id > 0 then
            local pseudo = type(carte.username) == 'string' and carte.username:match('^[%w%._%-]+$')
            profils[id] = {
                avatar = GFLobbyCfx.avatarUrl(carte.avatar_template),
                pseudo = pseudo and #pseudo <= 60 and pseudo or nil,
                depuis = type(carte.created_at) == 'string' and carte.created_at:match('^(%d%d%d%d%-%d%d%-%d%d)') or nil,
                titre = texteSur(carte.title, 60),
            }
        end
    end
    return profils
end
