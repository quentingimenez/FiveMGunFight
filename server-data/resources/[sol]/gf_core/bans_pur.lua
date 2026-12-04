-- =============================================================================
--  gf_core - BANNISSEMENTS (module pur, Lua 5.4, aucune native FiveM)
--  Durées saisies, raison nettoyée, identifiants retenus pour un ban, validité
--  à une date donnée et message de connexion. Aucune adresse IP n'est retenue :
--  les seuls types acceptés sont license, license2, fivem, discord et steam.
--  Chargé par fxmanifest dans gf_core, et par dofile dans tests/lua/.
-- =============================================================================

BansPur = {}

local TYPES_RETENUS = { license = true, license2 = true, fivem = true, discord = true, steam = true }
local MAX_IDENTIFIANTS = 8
local MAX_VALEUR = 64
local MAX_RAISON = 80
local MULTIPLICATEUR = { m = 60, h = 3600, j = 86400, d = 86400 }

--- Durée saisie (`30m`, `2h`, `7j` ou `7d`) en secondes, bornée par minS et maxS.
--- `perm`, `perma` ou `definitif` donnent 0 : bannissement définitif.
--- Rend nil pour toute autre saisie (trop courte, trop longue, mal écrite).
--- @return integer|nil
function BansPur.dureeSecondes(texte, minS, maxS)
    if type(texte) ~= 'string' then return nil end
    if texte == 'perm' or texte == 'perma' or texte == 'definitif' then return 0 end
    local nombre, unite = texte:match('^(%d+)([mhjd])$')
    if not nombre then return nil end
    local valeur = tonumber(nombre)
    if not valeur or valeur <= 0 then return nil end
    local secondes = valeur * MULTIPLICATEUR[unite]
    if secondes < minS or secondes > maxS then return nil end
    return math.tointeger(secondes) or secondes
end

--- Tronque à `max` caractères UTF-8 (les colonnes VARCHAR comptent des caractères),
--- sans couper un caractère. Une séquence UTF-8 invalide ne garde que l'ASCII.
--- @return string
function BansPur.tronquer(texte, max)
    local longueur = utf8.len(texte)
    if not longueur then
        texte = texte:gsub('[\128-\255]', '')
        longueur = #texte
    end
    if longueur <= max then return texte end
    return texte:sub(1, utf8.offset(texte, max + 1) - 1)
end

--- Raison nettoyée : contrôles et séparateurs remplacés, espaces réduits,
--- 80 caractères au plus. « aucune raison » si rien ne reste.
--- @return string
function BansPur.raisonPropre(texte)
    if type(texte) ~= 'string' then return 'aucune raison' end
    local propre = texte:gsub('%c', ' '):gsub('[;|\\`"]', '')
    propre = propre:gsub('%s+', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    propre = BansPur.tronquer(propre, MAX_RAISON)
    propre = propre:gsub('%s+$', '')
    if propre == '' then return 'aucune raison' end
    return propre
end

--- Identifiants d'un joueur retenus pour un ban : { { type, valeur }, ... }.
--- Seuls les types de TYPES_RETENUS passent ; doublons et valeurs mal formées
--- sont écartés ; un seul par type (le premier) ; au plus MAX_IDENTIFIANTS entrées.
--- @return table
function BansPur.identifiantsBan(liste)
    local retenus, vus = {}, {}
    if type(liste) ~= 'table' then return retenus end
    for _, brut in ipairs(liste) do
        if #retenus >= MAX_IDENTIFIANTS then break end
        if type(brut) == 'string' then
            local typeId, valeur = brut:match('^(%w+):(.+)$')
            if typeId and TYPES_RETENUS[typeId] and #valeur <= MAX_VALEUR
                and valeur:match('^[%w_%-%.]+$') then
                -- Un seul identifiant par type : deux colonnes identiques feraient échouer l'INSERT.
                if not vus[typeId] then
                    vus[typeId] = true
                    retenus[#retenus + 1] = { type = typeId, valeur = valeur }
                end
            end
        end
    end
    return retenus
end

--- Vrai si le ban est en vigueur à l'instant `maintenant` (secondes Unix) :
--- non levé, et définitif ou pas encore échu.
--- @return boolean
function BansPur.estActif(ban, maintenant)
    if type(ban) ~= 'table' or type(maintenant) ~= 'number' then return false end
    if ban.levee_ts ~= nil then return false end
    if ban.expire_ts == nil then return true end
    return ban.expire_ts > maintenant
end

--- Message court affiché au joueur refusé : raison et fin (date ou « définitive »).
--- @return string
function BansPur.messageConnexion(raison, fin)
    return ('Banni : %s. Fin : %s.'):format(BansPur.raisonPropre(raison), fin or 'définitive')
end
