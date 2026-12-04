-- =============================================================================
--  gf_core - APPARITION RATÉE CÔTÉ SERVEUR
--
--  apparition.lua fournit la règle pure ; ce fichier tient le suivi des joueurs,
--  lit leur position par les natives et expose le tout à server.lua
--  (GfApparition).
-- =============================================================================

local Apparition = _G.Apparition
local suivis = {}

local M = {}

function M.ordonner(src, ordre)
    Apparition.ordonner(suivis, src, ordre)
end

function M.actualiser(src, champs)
    Apparition.actualiser(suivis, src, champs)
end

function M.observer(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return end
    Apparition.observer(suivis, src, GetEntityCoords(ped), Config.SpawnConfirmDistance)
end

function M.rejeu(src, protege)
    M.observer(src)
    return Apparition.rejeu(suivis, src, protege)
end

function M.oublier(src)
    suivis[src] = nil
end

_G.GfApparition = M
