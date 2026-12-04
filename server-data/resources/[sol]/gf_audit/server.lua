-- Audit passif : aucun envoi au client, aucune sanction, aucune modification
-- de l'état des joueurs. Les événements écoutés ici sont locaux au serveur.

local etat = AuditVie.nouveau()
local regles = {
    fenetreMortMs = Config.Audit.fenetreMortMs,
    graceMs = Config.Audit.graceMs,
    tolerance = Config.Audit.tolerance,
}

local positions = AuditPosition.nouveau()
local reglesPosition = Config.Audit.position
local Signalements = {} -- limite de débit du journal, par joueur (GardeEtat.signalable)

-- Joueurs audités : [src] = true. Tenue par les événements de gf_core, pour ne
-- demander aucun mode par export dans la boucle.
local Audites = {}

AddEventHandler('gf:modeJoined', function(src, mode)
    -- nil hors des modes audités : la boucle ne parcourt que les joueurs en match.
    Audites[src] = Config.Audit.modes[mode] and true or nil
end)

AddEventHandler('gf:spawned', function(src)
    AuditVie.apparition(etat, src, GetGameTimer(), regles)
    AuditPosition.apparition(positions, src, GetGameTimer(), reglesPosition)
end)

-- Le serveur vient de déplacer ce joueur (téléportation admin).
AddEventHandler('gf:teleported', function(src)
    if type(src) ~= 'number' then return end
    AuditPosition.sautPrevu(positions, src, GetGameTimer(), reglesPosition)
end)

-- Début ou fin du mode spectateur (mort en Attaque, vue admin).
AddEventHandler('gf:spectating', function(src, actif)
    if type(src) ~= 'number' or type(actif) ~= 'boolean' then return end
    AuditPosition.observateur(positions, src, actif, GetGameTimer(), reglesPosition)
end)

AddEventHandler('gf:armourGranted', function(src)
    AuditVie.soinAccorde(etat, src, GetGameTimer(), regles)
end)

AddEventHandler('gf:healGranted', function(src)
    AuditVie.soinAccorde(etat, src, GetGameTimer(), regles)
end)

AddEventHandler('gf:itemUsed', function(src, stat, quantite, dureeMs)
    AuditVie.objetUtilise(etat, src, stat, quantite, dureeMs, GetGameTimer(), regles)
end)

AddEventHandler('gf:hit', function(data)
    if type(data) ~= 'table' or type(data.victim) ~= 'number' then return end
    AuditVie.touche(etat, data.victim, data.willKill, data.accepted, GetGameTimer())
end)

AddEventHandler('gf:playerKilled', function(victim)
    if type(victim) == 'number' then AuditVie.mort(etat, victim) end
end)

AddEventHandler('gf:modeLeft', function(src)
    Audites[src] = nil
    AuditVie.oublier(etat, src)
    AuditPosition.oublier(positions, src)
end)

AddEventHandler('playerDropped', function()
    Audites[source] = nil
    AuditVie.oublier(etat, source)
    AuditPosition.oublier(positions, source)
    GardeEtat.oublier(Signalements, source)
end)

-- gf_audit redémarré en cours de partie : reprend les joueurs déjà en match.
for mode, actif in pairs(Config.Audit.modes) do
    if actif then
        for _, src in ipairs(exports.gf_core:GetPlayersInMode(mode)) do Audites[src] = true end
    end
end

-- Dépendances natives injectées dans le module pur validation.lua.
local DEPS_MORT = {
    ped = GetPlayerPed,
    health = GetEntityHealth,
    dead = function(p)
        local okDead, dead = pcall(IsEntityDead, p)
        return okDead and dead == true
    end,
}

local function auditerVie(src, ped, mort)
    local okMesure, vie, armure = pcall(function()
        return GetEntityHealth(ped), GetPedArmour(ped)
    end)
    if not okMesure then return end
    local anomalies = AuditVie.mesure(etat, src, vie, armure, mort, GetGameTimer(), regles)
    for _, anomalie in ipairs(anomalies) do
        anomalie.src = src
        TriggerEvent('gf:anomalie', anomalie)
        print(('[gf_audit] anomalie %s joueur %d'):format(tostring(anomalie.type), src))
    end
end

local releve = {} -- réutilisé d'un joueur à l'autre

-- Position vue par le serveur. Dans un véhicule, GetEntityCoords(ped) rend déjà
-- la position du véhicule, qui dépend du réseau de son propriétaire.
local function lireReleve(src, ped, mort)
    local pos = GetEntityCoords(ped)
    local vehicule = GetVehiclePedIsIn(ped, false)
    local silence = GetPlayerLastMsg(src)
    if vehicule ~= 0 then
        local proprietaire = NetworkGetEntityOwner(vehicule)
        if proprietaire > 0 and proprietaire ~= src then
            silence = math.max(silence, GetPlayerLastMsg(proprietaire))
        end
    end
    releve.x, releve.y = pos.x, pos.y
    releve.vehicule, releve.mort, releve.silenceMs = vehicule ~= 0, mort, silence
end

local function auditerPosition(src, ped, mort)
    local maintenant = GetGameTimer()
    local ok, erreur = pcall(lireReleve, src, ped, mort)
    if not ok then
        if GardeEtat.signalable(Signalements, src, 'lecture', maintenant, reglesPosition.signalementMs) then
            print(('[gf_audit] position illisible joueur %d : %s'):format(src, tostring(erreur)))
        end
        return
    end

    local anomalie = AuditPosition.mesure(positions, src, releve, maintenant, reglesPosition)
    if not anomalie then return end
    local signaler, ignores = GardeEtat.signalable(
        Signalements, src, anomalie.type, maintenant, reglesPosition.signalementMs)
    if not signaler then return end

    anomalie.src, anomalie.ignores = src, ignores
    TriggerEvent('gf:anomalie', anomalie)
    print(('[gf_audit] anomalie %s joueur %d : %.0f m en %d ms (permis %.0f m, %s)'):format(
        anomalie.type, src, anomalie.distance, anomalie.dureeMs, anomalie.permis,
        anomalie.vehicule and 'véhicule' or 'à pied'))
end

CreateThread(function()
    while true do
        Wait(Config.Audit.intervalleMs)
        if Config.Audit.enabled then
            for src in pairs(Audites) do
                local ped = GetPlayerPed(src)
                if ped and ped ~= 0 then
                    local mort = Validation.mortConfirmee(src, DEPS_MORT)
                    auditerVie(src, ped, mort)
                    if reglesPosition.enabled then auditerPosition(src, ped, mort) end
                end
            end
        end
    end
end)
