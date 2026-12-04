-- =============================================================================
--  gf_killcam - store.lua (serveur) : clips gardés en RAM pour les admins.
--  Expiration après KeepMs, plafonds MaxClips et MaxStoreChars (le plus ancien
--  part d'abord), liste sans données, lecture par id. Module pur : le temps est
--  passé en paramètre (maintenant, en ms). Seuls les champs de CHAMPS sont
--  copiés : aucun identifiant (licence, IP, ...) n'est jamais gardé ni listé.
--  Lancement (racine du dépôt) : lua5.4 tests/lua/killcam_store_test.lua
-- =============================================================================

GFKillcamStore = {}

local S = GFKillcamStore

-- Champs de meta gardés, et seuls exposés par la liste et par la lecture.
local CHAMPS = {
    'id', 'killedAt', 'killerName', 'killerId', 'victimName', 'victimId',
    'weapon', 'mode', 'durationMs',
}
local ID_MAX = 48

local function entierDe(valeur)
    if type(valeur) ~= 'number' then return nil end
    return math.tointeger(valeur)
end

local Store = {}
Store.__index = Store

-- Copie les seuls champs autorisés d'un clip reçu.
local function metaDe(clip)
    local meta = {}
    for _, champ in ipairs(CHAMPS) do meta[champ] = clip[champ] end
    return meta
end

-- Crée un stock. Options : keepMs, maxClips, maxChars (entiers strictement
-- positifs). Retourne nil si une option manque ou est invalide.
function S.nouveau(options)
    if type(options) ~= 'table' then return nil end
    local keepMs = entierDe(options.keepMs)
    local maxClips = entierDe(options.maxClips)
    local maxChars = entierDe(options.maxChars)
    if keepMs == nil or keepMs < 1 then return nil end
    if maxClips == nil or maxClips < 1 then return nil end
    if maxChars == nil or maxChars < 1 then return nil end
    return setmetatable({
        keepMs = keepMs,
        maxClips = maxClips,
        maxChars = maxChars,
        -- Du plus ancien au plus récent.
        clips = {},
        caracteres = 0,
    }, Store)
end

-- Retire le clip de rang donné et rend son budget de caractères.
function Store:_retirer(rang)
    local entree = table.remove(self.clips, rang)
    self.caracteres = self.caracteres - entree.chars
end

-- Retire les clips expirés : ceux dont l'âge atteint KeepMs.
function Store:_purger(maintenant)
    while #self.clips > 0 and maintenant - self.clips[1].t >= self.keepMs do
        self:_retirer(1)
    end
end

-- Rang et entrée d'un clip par identifiant, ou nil.
function Store:_trouver(id)
    for rang, entree in ipairs(self.clips) do
        if entree.id == id then return rang, entree end
    end
    return nil
end

-- Ajoute un clip. Refusé (false) si le clip est invalide, si son identifiant
-- est déjà présent, ou s'il dépasse à lui seul MaxStoreChars (sans rien effacer).
-- Sinon, efface le plus ancien tant que MaxClips ou MaxStoreChars seraient dépassés.
function Store:ajouter(maintenant, clip)
    if type(clip) ~= 'table' then return false end
    if type(clip.id) ~= 'string' or #clip.id == 0 or #clip.id > ID_MAX then return false end
    if type(clip.data) ~= 'string' or #clip.data == 0 then return false end
    local chars = #clip.data
    if chars > self.maxChars then return false end

    self:_purger(maintenant)
    if self:_trouver(clip.id) then return false end
    while #self.clips >= self.maxClips do self:_retirer(1) end
    while #self.clips > 0 and self.caracteres + chars > self.maxChars do self:_retirer(1) end

    self.clips[#self.clips + 1] = {
        id = clip.id,
        t = maintenant,
        chars = chars,
        data = clip.data,
        meta = metaDe(clip),
    }
    self.caracteres = self.caracteres + chars
    return true
end

-- Liste sans données, du plus récent au plus ancien : champs gardés et longueur.
function Store:liste(maintenant)
    self:_purger(maintenant)
    local resultat = {}
    for rang = #self.clips, 1, -1 do
        local entree = self.clips[rang]
        local ligne = {}
        for _, champ in ipairs(CHAMPS) do ligne[champ] = entree.meta[champ] end
        ligne.chars = entree.chars
        resultat[#resultat + 1] = ligne
    end
    return resultat
end

-- Clip complet (champs gardés et données) par identifiant, ou nil si absent ou
-- expiré. Retourne une copie : modifier le résultat ne touche pas au stock.
function Store:get(id, maintenant)
    self:_purger(maintenant)
    local _, entree = self:_trouver(id)
    if entree == nil then return nil end
    local copie = {}
    for _, champ in ipairs(CHAMPS) do copie[champ] = entree.meta[champ] end
    copie.data = entree.data
    return copie
end

-- Nombre de clips gardés et total de caractères, après purge.
function Store:bilan(maintenant)
    self:_purger(maintenant)
    return #self.clips, self.caracteres
end
