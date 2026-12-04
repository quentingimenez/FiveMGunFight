-- =============================================================================
--  gf_lobby - PETIT MESSAGE DE FILE (client)
--  `gf_lobby:queue` (file, votes, joueurs par mode, nombre en ligne) complète
--  l'état déjà reçu et part à la page. La scène (ped, apparences, caméra) n'est
--  jamais refaite ici : c'est le rôle de `gf_lobby:state` (client.lua).
-- =============================================================================

GFLobbyFile = {}

-- Complète `etat` avec le message. Faux si l'un des deux est inutilisable.
function GFLobbyFile.appliquer(etat, message)
    if type(etat) ~= 'table' or type(message) ~= 'table' then return false end
    if type(message.online) == 'number' then etat.online = message.online end
    if type(message.modes) == 'table' and type(etat.modes) == 'table' then
        for _, mode in ipairs(etat.modes) do
            local joueurs = message.modes[mode.id]
            -- Nombre : mode disponible. false : mode arrêté. Absent : inchangé.
            if joueurs ~= nil then
                mode.players = joueurs or 0
                mode.available = joueurs ~= false
            end
        end
    end
    if message.queue ~= nil then etat.queue = message.queue or nil end
    return true
end

RegisterNetEvent('gf_lobby:queue', function(message)
    local etat = GFLobbyClient.etat()
    if etat then
        if GFLobbyFile.appliquer(etat, message) then GFLobbyClient.envoyer('queue', message) end
    elseif LocalPlayer.state and LocalPlayer.state.gf_mode == 'lobby' then
        -- Le serveur nous croit au lobby, mais aucun état n'est arrivé.
        GFLobbyClient.redemander()
    end
end)
