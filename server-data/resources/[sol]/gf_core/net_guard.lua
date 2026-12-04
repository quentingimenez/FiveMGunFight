-- =============================================================================
--  gf_core - GARDE RÉSEAU (module serveur pur, SEC-06)
--  Décide quelles actions réseau d'un client sont refusées. Aucune native FiveM
--  ici : server_net_guard.lua lit l'événement, annule et écrit le journal.
--
--  Règle 1 : un client agit sur SON personnage, jamais sur celui d'un autre
--  joueur. Un événement de jeu visant un personnage est refusé seulement si ce
--  personnage a pour propriétaire réseau un autre joueur que l'expéditeur. Ses
--  propres armes, tâches, effets et tirs passent, y compris ceux du jeu normal.
--  Règle 2 : dans le doute (identifiant absent ou invalide, entité inconnue,
--  pas de propriétaire), l'événement passe. Un joueur honnête ne doit jamais
--  perdre son équipement ni sa voiture ici.
-- =============================================================================

GardeReseau = {}

-- Événements de jeu qui visent un personnage, et où lire son identifiant réseau
-- dans le contenu reçu. fireEvent : liste de feux, seuls ceux qui ont isEntity
-- visent une entité. ptFxEvent : seulement si isOnEntity.
GardeReseau.VISANT_UN_PERSONNAGE = {
    giveWeaponEvent = 'pedId',
    removeWeaponEvent = 'pedId',
    removeAllWeaponsEvent = 'pedId',
    clearPedTasksEvent = 'pedId',
    startProjectileEvent = 'ownerId',
    ptFxEvent = 'entityNetId',
    fireEvent = 'entityGlobalId',
}

-- Types d'entité (GetEntityType) et de population (GetEntityPopulationType).
local PED, VEHICULE, OBJET = 1, 2, 3
local POPULATION_MISSION = 7 -- créée par un script ; 1 à 6 : décor du jeu
local IDENTIFIANT_MAX = 8191 -- identifiant réseau d'objet : 13 bits

--- Identifiant réseau valide, ou nil. Le contenu vient du client : seul un entier est accepté.
local function identifiant(valeur)
    if type(valeur) == 'number' and valeur >= 1 and valeur <= IDENTIFIANT_MAX and valeur % 1 == 0 then
        return valeur
    end
    return nil
end

--- Liste des feux d'un fireEvent. FXServer sérialise ce message comme un
--- tableau d'un seul élément (MSGPACK_DEFINE) : la liste seule est acceptée aussi.
local function feux(data)
    if type(data[1]) == 'table' and data[1].isEntity == nil then return data[1] end
    return data
end

--- Identifiants réseau des personnages visés par l'événement.
--- @param evenement string Nom d'un événement de VISANT_UN_PERSONNAGE
--- @param data any Contenu reçu du client (non fiable)
--- @return table Liste d'identifiants valides, possiblement vide
function GardeReseau.visees(evenement, data)
    local champ = GardeReseau.VISANT_UN_PERSONNAGE[evenement]
    local ids = {}
    if champ == nil or type(data) ~= 'table' then return ids end
    if evenement == 'fireEvent' then
        for _, feu in ipairs(feux(data)) do
            if type(feu) == 'table' and feu.isEntity == true and identifiant(feu[champ]) then
                ids[#ids + 1] = feu[champ]
            end
        end
    elseif evenement == 'ptFxEvent' then
        if data.isOnEntity == true and identifiant(data[champ]) then ids[#ids + 1] = data[champ] end
    elseif identifiant(data[champ]) then
        ids[#ids + 1] = data[champ]
    end
    return ids
end

--- Dit si un événement qui vise un personnage est refusé : oui si l'un de ces
--- personnages a pour propriétaire un autre joueur que l'expéditeur.
--- @param evenement string Nom d'un événement de VISANT_UN_PERSONNAGE
--- @param data any Contenu reçu du client (non fiable)
--- @param expediteur number|nil Joueur qui envoie ; nil : inconnu, jamais « soi-même »
--- @param entiteDe function(id) Renvoie { type, proprietaire }, ou nil si l'entité n'existe pas
--- @return string|nil Détail pour le journal si refusé, sinon nil
function GardeReseau.refusePersonnage(evenement, data, expediteur, entiteDe)
    for _, id in ipairs(GardeReseau.visees(evenement, data)) do
        local entite = entiteDe(id)
        if entite and entite.type == PED and entite.proprietaire ~= nil
            and entite.proprietaire ~= -1 and entite.proprietaire ~= expediteur then
            return ('personnage id=%d, proprietaire=%s'):format(id, tostring(entite.proprietaire))
        end
    end
    return nil
end

--- Ensemble des véhicules permis, ou nil si le catalogue n'est pas publié.
--- @param versions any GlobalState.gf_vehicle_versions : [modèle] = version
--- @param enPlus table Modèles ajoutés dans la config
--- @return table|nil [hash non signé] = true
function GardeReseau.vehiculesPermis(versions, enPlus)
    if type(versions) ~= 'table' or next(versions) == nil then return nil end
    local ensemble = ShotValidation.ensembleArmes(enPlus)
    for modele in pairs(versions) do
        ensemble[ShotValidation.joaat(modele)] = true
    end
    return ensemble
end

-- Modèle créé par un script et connu, mais hors de la liste. Renvoie son hash.
local function modeleEtranger(entite, permis)
    if entite.population ~= POPULATION_MISSION or not permis then return nil end
    local modele = ShotValidation.normaliserHash(entite.modele)
    if modele == 0 or permis[modele] then return nil end -- 0 : pas encore reçu
    return modele
end

--- Dit si une entité créée par un client est refusée.
--- @param entite table { type, joueur, population, modele, script }
--- @param permis table { vehicules = ensemble|nil, peds = ensemble, scripts = ensemble }
--- @return string|nil Détail pour le journal si l'entité est refusée, sinon nil
function GardeReseau.entiteRefusee(entite, permis)
    if entite.type == VEHICULE then
        local modele = modeleEtranger(entite, permis.vehicules)
        return modele and ('vehicule modele=%d'):format(modele)
    elseif entite.type == PED and not entite.joueur then
        local modele = modeleEtranger(entite, permis.peds)
        return modele and ('ped modele=%d'):format(modele)
    elseif entite.type == OBJET and entite.script and entite.script ~= ''
        and not permis.scripts[entite.script] then
        return 'objet modele=' .. tostring(entite.modele)
    end
    return nil
end
