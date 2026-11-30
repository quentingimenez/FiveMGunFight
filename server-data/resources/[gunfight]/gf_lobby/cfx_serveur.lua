-- =============================================================================
--  gf_lobby - PROFIL CFX.RE (serveur)
--  À l'arrivée d'un joueur, lit son compte Cfx.re (`fivem:`) et demande sa
--  carte publique au forum Cfx.re (photo, pseudo, inscription, titre). Les
--  demandes proches sont groupées en une requête, et les profils gardés en
--  cache. Sans compte Cfx.re lié, ou si le forum ne répond pas, le lobby garde
--  l'initiale. Règles et vérifications : cfx.lua. docs/lobby.md § Profil Cfx.re.
-- =============================================================================

local Etat = GfLobbyEtat
local Cfx = GFLobbyCfx

local CACHE_S = 6 * 3600      -- un profil est redemandé au plus toutes les 6 h
local REGROUPEMENT_MS = 1500  -- arrivées proches : une seule requête au forum
local ECHEC_S = 300           -- forum injoignable : nouvel essai après 5 min

local cache = {}       -- [idCfx] = { profil, a }
local attente = {}     -- [idCfx] = { [src] = true }
local envoiPrevu = false
local dernierEchec = 0

local function attribuer(src, profil)
    if not GetPlayerName(src) then return end
    Etat.Cfx[src] = profil
    local party = Etat.findParty(src)
    if party then Etat.broadcastParty(party.id) else Etat.sendState(src) end
end

local function envoyer()
    envoiPrevu = false
    local ids, joueurs = {}, attente
    attente = {}
    for id in pairs(joueurs) do ids[#ids + 1] = id end
    local url = Cfx.urlCartes(ids)
    if not url then return end
    PerformHttpRequest(url, function(code, corps)
        if code ~= 200 or type(corps) ~= 'string' then
            dernierEchec = os.time()
            Etat.log(('profil Cfx.re indisponible (HTTP %s)'):format(tostring(code)))
            return
        end
        local ok, donnees = pcall(json.decode, corps)
        local profils = ok and Cfx.lireCartes(donnees) or {}
        for id, srcs in pairs(joueurs) do
            local profil = profils[id]
            if profil then
                cache[id] = { profil = profil, a = os.time() }
                for src in pairs(srcs) do attribuer(src, profil) end
            end
        end
    end, 'GET', '', { ['Accept'] = 'application/json', ['User-Agent'] = 'GunfightServer' })
end

local function demander(src)
    src = tonumber(src)
    if not src then return end
    local id = Cfx.idCfx(GetPlayerIdentifiers(src))
    if not id then return end
    local enCache = cache[id]
    if enCache and os.time() - enCache.a < CACHE_S then
        attribuer(src, enCache.profil)
        return
    end
    if os.time() - dernierEchec < ECHEC_S then return end
    attente[id] = attente[id] or {}
    attente[id][src] = true
    if not envoiPrevu then
        envoiPrevu = true
        SetTimeout(REGROUPEMENT_MS, envoyer)
    end
end

AddEventHandler('playerJoining', function()
    demander(source)
end)

AddEventHandler('playerDropped', function()
    Etat.Cfx[source] = nil
end)

-- Redémarrage de la ressource : les joueurs déjà connectés retrouvent leur photo.
AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, joueur in ipairs(GetPlayers()) do demander(joueur) end
end)

--- Profil Cfx.re d'un joueur ({ avatar, pseudo, depuis, titre }) ou nil.
exports('GetCfxProfile', function(src)
    return Etat.Cfx[tonumber(src)]
end)
