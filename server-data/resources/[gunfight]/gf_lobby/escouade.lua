-- =============================================================================
--  gf_lobby - ESCOUADES ET INVITATIONS
--  Creation, depart, invitation, exclusion et choix du mode.
-- =============================================================================

local Etat = GfLobbyEtat
local Fichier = GfLobbyFichier
local Players = Etat.Players
local Parties = Etat.Parties
local Invites = Etat.Invites
local Votes = Etat.Votes
local Queue = Etat.Queue
local findParty = Etat.findParty
local ensurePlayer = Etat.ensurePlayer
local displayNameOf = Etat.displayNameOf
local notify = Etat.notify
local sendState = Etat.sendState
local broadcastParty = Etat.broadcastParty
local defaultModeId = Etat.defaultModeId
local setBucket = Etat.setBucket
local findMode = Etat.findMode
local isModeAvailable = Etat.isModeAvailable
local broadcastQueueState = Fichier.broadcastQueueState

local nextPartyId = 1

local function createParty(src)
    local player = Players[src]
    if not player then return nil end

    local id = nextPartyId
    nextPartyId = nextPartyId + 1

    local party = {
        id = id,
        leader = src,
        members = { src },
        selectedMode = defaultModeId(),
        launching = false,
    }
    Parties[id] = party
    player.partyId = id
    setBucket(src, id)
    return party
end

local function removeFromParty(src)
    local player = Players[src]
    -- Changement d'escouade (ou déconnexion) : le vote n'est plus légitime.
    Votes[src] = nil
    if not player then return end

    local party = findParty(src)
    if not party then
        player.partyId = nil
        return
    end

    local index = nil
    for i, member in ipairs(party.members) do
        if member == src then
            index = i
            break
        end
    end
    if not index then
        player.partyId = nil
        return
    end

    table.remove(party.members, index)
    player.partyId = nil

    if #party.members == 0 then
        -- Escouade dissoute : on garde son id local pour purger la file.
        local partyId = party.id
        Parties[partyId] = nil
        LobbyQueue.leave(Queue, partyId)
        for _, member in ipairs(party.members) do
            Votes[member] = nil
        end
        broadcastQueueState()
        return
    end

    if party.leader == src then
        party.leader = party.members[1]
        notify(party.leader, "Tu es le nouveau chef de l'escouade.", 'info')
    end

    broadcastParty(party.id)
end

local function joinLobby(src)
    local player = ensurePlayer(src)
    if not player then return end
    -- Personnage pas encore lu en base : un état sans personnage ouvrirait le
    -- créateur à tort. characters.lua rappelle joinLobby à la fin de la lecture.
    if not player.characterReady then return end

    player.inLobby = true
    if not findParty(src) then
        createParty(src)
    end
    setBucket(src, player.partyId)
    broadcastParty(player.partyId)
    broadcastQueueState()
end

-- Fin de la custom de voiture (gf_inventory) : remet un joueur du lobby dans le
-- monde de son escouade actuelle. Rend false s'il n'est pas au lobby.
exports('RestoreLobbyWorld', function(src)
    local party = findParty(src)
    if not party or not Players[src].inLobby then return false end
    setBucket(src, party.id)
    return true
end)

local function leaveLobby(src)
    local player = Players[src]
    if not player or not player.inLobby then return end

    -- L'escouade est conservée pendant le match : seul inLobby change, la
    -- partyId reste pour retrouver l'escouade au retour dans le lobby.
    player.inLobby = false
    broadcastParty(player.partyId)
    broadcastQueueState()
    TriggerClientEvent('gf_lobby:close', src)
end

local function invitePayload(invite)
    local party = Parties[invite.partyId]
    local leader = party and party.leader or invite.from
    return {
        partyId = invite.partyId,
        from = {
            id = invite.from,
            name = displayNameOf(invite.from),
        },
        leader = {
            id = leader,
            name = displayNameOf(leader),
        },
        expiresIn = math.max(0, invite.expiresAt - os.time()) * 1000,
    }
end

local function clearExpiredInvite(target)
    local invite = Invites[target]
    if not invite then return nil end
    if os.time() > invite.expiresAt then
        Invites[target] = nil
        return nil
    end
    return invite
end

local function acceptInvite(src, invite)
    local player = Players[src]
    local party = Parties[invite.partyId]
    if not player or not player.inLobby then
        notify(src, "Tu n'es plus dans le lobby.", 'error')
        return
    end
    if not player.character then
        notify(src, 'Crée ton personnage avant de rejoindre une escouade.', 'error')
        return
    end
    if not party then
        notify(src, "Cette escouade n'existe plus.", 'error')
        return
    end
    if #party.members >= Config.Party.maxSize then
        notify(src, "L'escouade est complète.", 'error')
        return
    end
    for _, member in ipairs(party.members) do
        if member == src then
            notify(src, 'Tu fais déjà partie de cette escouade.', 'error')
            return
        end
    end

    local current = findParty(src)
    if current and #current.members > 1 then
        notify(src, "Quitte ton escouade actuelle avant d'en rejoindre une autre.", 'error')
        return
    end

    if current then
        removeFromParty(src)
    end
    Invites[src] = nil

    party.members[#party.members + 1] = src
    player.partyId = party.id
    setBucket(src, party.id)
    notify(src, "Tu as rejoint l'escouade.", 'success')
    broadcastParty(party.id)
    broadcastQueueState()
end

local function leaveParty(src)
    local player = Players[src]
    local party = findParty(src)
    if not player or not player.inLobby or not party then
        notify(src, "Tu n'es pas dans une escouade.", 'error')
        return
    end
    if #party.members <= 1 then
        notify(src, 'Tu es déjà seul dans ton escouade.', 'info')
        return
    end

    removeFromParty(src)
    createParty(src)
    sendState(src)
    broadcastQueueState()
end

local function kickMember(src, target)
    local player = Players[src]
    local party = findParty(src)
    if not player or not party or party.leader ~= src then
        notify(src, "Seul le chef peut exclure un membre.", 'error')
        return
    end
    if target == src then
        notify(src, 'Tu ne peux pas t’exclure toi-même.', 'error')
        return
    end

    local memberPlayer = Players[target]
    if not memberPlayer or memberPlayer.partyId ~= party.id then
        notify(src, "Ce joueur n'est pas dans ton escouade.", 'error')
        return
    end

    removeFromParty(target)
    -- Recréer une escouade solo uniquement si le joueur est encore dans le
    -- lobby : sinon il resterait 'inLobby=false' avec une party fantôme.
    if memberPlayer.inLobby then
        createParty(target)
        sendState(target)
    end
    notify(target, "Tu as été exclu de l'escouade.", 'info')
    notify(src, "Membre exclu de l'escouade.", 'success')
    broadcastQueueState()
end

local function selectMode(src, modeId)
    local player = Players[src]
    local party = findParty(src)
    if not player or not party or party.leader ~= src then
        notify(src, 'Seul le chef choisit le mode de jeu.', 'error')
        return
    end

    local mode = findMode(modeId)
    if not mode or not isModeAvailable(mode) then
        notify(src, 'Ce mode n’est pas disponible.', 'error')
        return
    end

    local now = GetGameTimer()
    if now - player.lastMode < Config.Party.modeCooldown * 1000 then
        notify(src, 'Patiente avant de changer de mode.', 'info')
        return
    end

    player.lastMode = now
    party.selectedMode = mode.id
    broadcastParty(party.id)
end

GfLobbyEscouade = {
    createParty = createParty,
    removeFromParty = removeFromParty,
    joinLobby = joinLobby,
    leaveLobby = leaveLobby,
    invitePayload = invitePayload,
    clearExpiredInvite = clearExpiredInvite,
    acceptInvite = acceptInvite,
    leaveParty = leaveParty,
    kickMember = kickMember,
    selectMode = selectMode,
}
