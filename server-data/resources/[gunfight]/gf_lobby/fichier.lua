-- =============================================================================
--  gf_lobby - FILE D'ATTENTE
--  Inscription des escouades, votes de carte et etat de la file.
-- =============================================================================

local Etat = GfLobbyEtat
local Players = Etat.Players
local Parties = Etat.Parties
local Votes = Etat.Votes
local Queue = Etat.Queue
local findParty = Etat.findParty
local findMode = Etat.findMode
local isModeAvailable = Etat.isModeAvailable
local notify = Etat.notify
local sendState = Etat.sendState

-- Cache des choix de carte exposés par gf_attack. Même une liste vide est
-- mémorisée : sans cela on rappellerait l'export à chaque state pendant 3 s.
local choicesCache = {}
local choicesCacheAt = -math.huge

-- ---------------------------------------------------------------------------
--  File de recherche par escouade (Attaque de zone)
-- ---------------------------------------------------------------------------

local function queueMin()
    return (Config.Matchmaking and Config.Matchmaking.attackMin) or 20
end

local function queueMax()
    return (Config.Matchmaking and Config.Matchmaking.attackMax) or 30
end

-- Un joueur est éligible s'il est présent, dans le lobby et a un personnage.
local function isEligible(src)
    local player = Players[src]
    return player ~= nil and player.inLobby == true and type(player.character) == 'table'
end

-- Choix de carte proposés par gf_attack, dans l'ordre de la rotation. Le cache
-- couvre 3 s et mémorise aussi une liste vide ; toute erreur d'export donne [].
local function mapChoices()
    local now = GetGameTimer()
    if now - choicesCacheAt < 3000 then
        return choicesCache
    end
    choicesCacheAt = now
    choicesCache = {}

    if GetResourceState('gf_attack') ~= 'started' then
        return choicesCache
    end

    local ok, choices = pcall(function()
        return exports.gf_attack:GetMapChoices()
    end)
    if not ok or type(choices) ~= 'table' then
        return choicesCache
    end

    for _, choice in ipairs(choices) do
        if type(choice) == 'table'
            and type(choice.id) == 'string'
            and choice.id ~= ''
            and #choice.id <= 64
            and type(choice.name) == 'string' then
            choicesCache[#choicesCache + 1] = { id = choice.id, name = choice.name }
        end
    end
    return choicesCache
end

-- Joueurs dont le vote compte : éligibles et appartenant à une escouade inscrite
-- dans la file. Tri par src pour que le résultat soit déterministe.
local function votersList()
    local voters = {}
    for _, rawId in ipairs(GetPlayers()) do
        local src = tonumber(rawId)
        if src and isEligible(src) then
            local party = findParty(src)
            if party and LobbyQueue.has(Queue, party.id) then
                voters[#voters + 1] = src
            end
        end
    end
    table.sort(voters)
    return voters
end

-- État de la file envoyé au client : visible par tout le lobby, inscrit ou non.
local function queueState(src)
    local mode = findMode('attack')
    if not isModeAvailable(mode) then return nil end
    local player = Players[src]
    local party = player and findParty(src)
    -- Un seul appel pour éviter qu'un rafraîchissement du cache au milieu du
    -- calcul ne donne des votes et des cartes incohérents.
    local choices = mapChoices()
    local voters = votersList()
    local _, counts = LobbyQueue.tally(Votes, voters, choices, math.random)
    local maps = {}
    for _, choice in ipairs(choices) do
        maps[#maps + 1] = {
            id = choice.id,
            name = choice.name,
            votes = counts[choice.id] or 0,
        }
    end

    local myVote = Votes[src]
    if myVote ~= nil then
        local valid = false
        for _, voter in ipairs(voters) do
            if voter == src then valid = true break end
        end
        if not valid then
            myVote = nil
        else
            valid = false
            for _, choice in ipairs(choices) do
                if choice.id == myVote then valid = true break end
            end
            if not valid then myVote = nil end
        end
    end

    return {
        mode = 'attack',
        size = LobbyQueue.count(Queue, Parties, isEligible),
        min = queueMin(),
        max = queueMax(),
        joined = party ~= nil and LobbyQueue.has(Queue, party.id) == true,
        parties = #LobbyQueue.ready(Queue, Parties, isEligible),
        maps = maps,
        myVote = myVote,
    }
end

-- Diffuse l'état à tous les joueurs du lobby (compteur et bouton QUITTER LA FILE).
local function broadcastQueueState()
    for _, rawId in ipairs(GetPlayers()) do
        local src = tonumber(rawId)
        local player = src and Players[src]
        if player and player.inLobby then
            sendState(src)
        end
    end
end
-- Inscrit l'escouade du chef dans la file d'Attaque de zone. Tous les membres
-- doivent être présents et avoir créé leur personnage.
local function joinQueue(src, mode, party)
    if LobbyQueue.has(Queue, party.id) then
        notify(src, ('Ton escouade est déjà dans la file (%d/%d joueurs).'):format(
            LobbyQueue.count(Queue, Parties, isEligible), queueMin()
        ), 'info')
        return
    end

    for _, member in ipairs(party.members) do
        local memberPlayer = Players[member]
        if not memberPlayer or not memberPlayer.inLobby then
            notify(src, 'Tous les membres doivent être dans le lobby.', 'error')
            return
        end
        if type(memberPlayer.character) ~= 'table' then
            notify(src, 'Tous les membres doivent avoir créé leur personnage.', 'error')
            return
        end
    end

    LobbyQueue.join(Queue, party.id, mode.id)
    Players[src].lastMode = GetGameTimer()
    notify(src, ('Escouade inscrite dans la file : %d/%d joueurs.'):format(
        LobbyQueue.count(Queue, Parties, isEligible), queueMin()
    ), 'success')
    broadcastQueueState()
end

-- Retrait volontaire par le chef via le bouton QUITTER LA FILE.
local function cancelQueue(src)
    local party = findParty(src)
    if not party or party.leader ~= src then
        notify(src, "Seul le chef peut retirer l'escouade de la file.", 'error')
        return false
    end
    if not LobbyQueue.has(Queue, party.id) then
        notify(src, "Ton escouade n'est pas dans la file.", 'info')
        return false
    end
    LobbyQueue.leave(Queue, party.id)
    for _, member in ipairs(party.members) do
        Votes[member] = nil
    end
    notify(src, 'Escouade retirée de la file.', 'info')
    broadcastQueueState()
    return true
end

GfLobbyFichier = {
    queueMin = queueMin,
    queueMax = queueMax,
    isEligible = isEligible,
    mapChoices = mapChoices,
    queueState = queueState,
    broadcastQueueState = broadcastQueueState,
    joinQueue = joinQueue,
    cancelQueue = cancelQueue,
}
Etat.queueState = queueState
