-- =============================================================================
--  gf_lobby - PROFIL DU JOUEUR : DISCORD, SINON CFX.RE, SINON STEAM (serveur)
--  À l'arrivée d'un joueur :
--   0. profil Discord (`discord:`) d'abord, si la convar gf_discord_bot_token
--      contient un jeton de bot (secret, hors Git) : Discord est requis pour
--      jouer (gf_discord, ADR 0008) ;
--   1. sans photo Discord : carte publique du forum Cfx.re (`fivem:`, photo,
--      pseudo, inscription, titre), arrivées proches groupées en une requête ;
--   2. sans photo Cfx.re : profil Steam public (`steam:`), sans clé d'API ;
--   3. sinon : profil Discord, s'il n'a pas déjà été essayé.
--  Profils gardés en cache. Rien trouvé : le lobby garde l'initiale.
--  Règles et vérifications : cfx.lua. docs/lobby.md § Profil Cfx.re.
-- =============================================================================

local Etat = GfLobbyEtat
local Cfx = GFLobbyCfx

local CACHE_S = 6 * 3600      -- un profil est redemandé au plus toutes les 6 h
local REGROUPEMENT_MS = 1500  -- arrivées proches : une seule requête au forum
local ECHEC_S = 300           -- service injoignable : nouvel essai après 5 min
local ENTETES = { ['Accept'] = 'application/json', ['User-Agent'] = 'GunfightServer' }

local cache = {}       -- ['source:id'] = { profil (ou false : rien trouvé), a }
local echecs = {}      -- [source] = os.time() du dernier échec
local attenteCfx = {}  -- [idCfx] = { [src] = true }
local envoiPrevu = false

local function attribuer(src, profil)
    if not GetPlayerName(src) then return end
    Etat.Cfx[src] = profil
    local party = Etat.findParty(src)
    if party then Etat.broadcastParty(party.id) else Etat.sendState(src) end
end

-- Cache : true si la clé est connue et fraîche (profil trouvé ou absence notée).
local function depuisCache(src, cle)
    local entree = cache[cle]
    if not entree or os.time() - entree.a >= CACHE_S then return false end
    if entree.profil then attribuer(src, entree.profil) end
    return true, entree.profil
end

local function noter(cle, profil)
    cache[cle] = { profil = profil or false, a = os.time() }
end

local function disponible(source)
    return os.time() - (echecs[source] or 0) >= ECHEC_S
end

local function jetonDiscord()
    return GetConvar('gf_discord_bot_token', '')
end

-- Discord, si un jeton de bot est configuré. `suite` est appelée quand
-- Discord ne donne pas de photo (absent, sans photo, injoignable).
local function essayerDiscord(src, identifiants, suite)
    suite = suite or function() end
    local id = Cfx.idDiscord(identifiants)
    local jeton = jetonDiscord()
    if not id or jeton == '' or not disponible('discord') then return suite() end
    local cle = 'discord:' .. id
    local connu, trouve = depuisCache(src, cle)
    if connu then
        if not trouve then suite() end
        return
    end
    local entetes = { ['Authorization'] = 'Bot ' .. jeton, ['User-Agent'] = ENTETES['User-Agent'] }
    PerformHttpRequest(Cfx.urlDiscord(id), function(code, corps)
        if code ~= 200 then
            if code ~= 404 then echecs.discord = os.time() else noter(cle, nil) end
            Etat.log(('profil Discord indisponible (HTTP %s)'):format(tostring(code)))
            return suite()
        end
        local ok, donnees = pcall(json.decode, corps or '')
        local profil = ok and Cfx.lireDiscord(donnees) or nil
        noter(cle, profil)
        if profil then attribuer(src, profil) else suite() end
    end, 'GET', '', entetes)
end

-- 2. Profil Steam public, puis Discord s'il n'y a rien.
local function essayerSteam(src, identifiants)
    local id = Cfx.idSteam(identifiants)
    if not id or not disponible('steam') then return essayerDiscord(src, identifiants) end
    local cle = 'steam:' .. id
    local connu, profil = depuisCache(src, cle)
    if connu then
        if not profil then essayerDiscord(src, identifiants) end
        return
    end
    PerformHttpRequest(Cfx.urlSteam(id), function(code, corps)
        if code ~= 200 then
            echecs.steam = os.time()
            Etat.log(('profil Steam indisponible (HTTP %s)'):format(tostring(code)))
            return essayerDiscord(src, identifiants)
        end
        local trouve = Cfx.lireSteam(corps)
        noter(cle, trouve)
        if trouve then attribuer(src, trouve) else essayerDiscord(src, identifiants) end
    end, 'GET', '', { ['User-Agent'] = ENTETES['User-Agent'] })
end

local function secours(src)
    if GetPlayerName(src) then essayerSteam(src, GetPlayerIdentifiers(src)) end
end

-- 1. Cartes du forum Cfx.re, groupées.
local function envoyerCfx()
    envoiPrevu = false
    local ids, joueurs = {}, attenteCfx
    attenteCfx = {}
    for id in pairs(joueurs) do ids[#ids + 1] = id end
    local url = Cfx.urlCartes(ids)
    if not url then return end
    PerformHttpRequest(url, function(code, corps)
        local profils = {}
        if code == 200 and type(corps) == 'string' then
            local ok, donnees = pcall(json.decode, corps)
            profils = ok and Cfx.lireCartes(donnees) or {}
        else
            echecs.cfx = os.time()
            Etat.log(('profil Cfx.re indisponible (HTTP %s)'):format(tostring(code)))
        end
        for id, srcs in pairs(joueurs) do
            local profil = profils[id]
            if profil and profil.avatar then
                noter('cfx:' .. id, profil)
                for src in pairs(srcs) do attribuer(src, profil) end
            else
                if code == 200 then noter('cfx:' .. id, nil) end
                for src in pairs(srcs) do secours(src) end
            end
        end
    end, 'GET', '', ENTETES)
end

local function demanderCfx(src)
    if not GetPlayerName(src) then return end
    local id = Cfx.idCfx(GetPlayerIdentifiers(src))
    if not id or not disponible('cfx') then return secours(src) end
    local connu, profil = depuisCache(src, 'cfx:' .. id)
    if connu then
        if not profil then secours(src) end
        return
    end
    attenteCfx[id] = attenteCfx[id] or {}
    attenteCfx[id][src] = true
    if not envoiPrevu then
        envoiPrevu = true
        SetTimeout(REGROUPEMENT_MS, envoyerCfx)
    end
end

local function demander(src)
    src = tonumber(src)
    if not src or not GetPlayerName(src) then return end
    local identifiants = GetPlayerIdentifiers(src)
    if Cfx.premiereSource(identifiants, jetonDiscord() ~= '') == 'discord' then
        return essayerDiscord(src, identifiants, function() demanderCfx(src) end)
    end
    demanderCfx(src)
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

--- Profil du joueur ({ source, avatar, pseudo, depuis, titre }) ou nil.
exports('GetCfxProfile', function(src)
    return Etat.Cfx[tonumber(src)]
end)
