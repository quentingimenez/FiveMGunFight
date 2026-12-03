-- =============================================================================
--  Garde réseau de gf_core (net_guard.lua et server_net_guard.lua), SEC-06.
--  Lancement (depuis la racine du dépôt) : lua5.4 tests/lua/net_guard_test.lua
--  Les vrais fichiers sont chargés dans un faux FXServer : on émet l'événement
--  de jeu comme FXServer (expéditeur en chaîne), puis on regarde s'il est
--  annulé et ce qui est écrit au journal.
-- =============================================================================

package.path = (os.getenv('GF_ROOT') or '.') .. '/tests/lua/lib/?.lua;' .. package.path
local T = require('assert')
local F = require('fivem')

local CORE = 'server-data/resources/[gunfight]/gf_core/'

-- Types d'entité et de population de FXServer (ServerGameState.h, ePopType).
local PED, VEHICULE, OBJET = 1, 2, 3
local AMBIANT, PERMANENT, MISSION = 5, 6, 7
local PROPRIETAIRE_PAR_DEFAUT = 7

--- Charge le garde. Renvoie un etat avec :
---   etat.poser(netId, champs) : entité réseau connue du serveur sous cet identifiant ;
---   etat.creer(champs)        : entityCreating, renvoie true si l'entité est refusée ;
---   etat.emettre(nom, ...)    : émet un événement, renvoie true s'il est annulé.
local function charger(reglages)
    reglages = reglages or {}
    local etat = { annule = false, journal = {}, entites = {}, netIds = {} }
    -- Comme FXServer : un natif appelé sur une entité absente lève une erreur.
    local function entite(handle, typeA, typeB)
        local e = etat.entites[handle] or error('natif appelé sur une entité absente')
        if typeA and e.type ~= typeA and e.type ~= typeB then error('natif appelé sur le mauvais type') end
        return e
    end

    local sb = F.sandbox({
        resource = 'gf_core',
        globals = {
            CancelEvent = function() etat.annule = true end,
            GetPlayerName = function(src)
                if src == 99 then return nil end
                return 'Joueur' .. tostring(src)
            end,
            DoesEntityExist = function(h) return etat.entites[h] ~= nil end,
            NetworkGetEntityFromNetworkId = function(id) return etat.netIds[id] or 0 end,
            GetEntityType = function(h) return entite(h).type end,
            NetworkGetEntityOwner = function(h) return entite(h).proprietaire or -1 end,
            IsPedAPlayer = function(h) return entite(h, PED).joueur or false end,
            GetEntityPopulationType = function(h) return entite(h, PED, VEHICULE).population end,
            GetEntityModel = function(h) return entite(h).modele end,
            GetEntityScript = function(h) return entite(h).script end,
            print = function(texte) etat.journal[#etat.journal + 1] = texte end,
        },
    })
    if reglages.versions ~= nil then
        sb.env.GlobalState.gf_vehicle_versions = reglages.versions
    end
    sb:load(CORE .. 'config.lua')
    if reglages.config then reglages.config(sb.env.Config) end
    sb:load(CORE .. 'shot_validation.lua')
    sb:load(CORE .. 'state_guard.lua')
    sb:load(CORE .. 'net_guard.lua')
    sb:load(CORE .. 'server_net_guard.lua')

    function etat.emettre(nom, ...)
        etat.annule = false
        sb:emit(nom, ...)
        return etat.annule
    end
    --- Ajoute une entité au serveur ; renvoie son handle.
    local function ajouter(champs)
        local handle = #etat.entites + 1
        champs.proprietaire = champs.proprietaire or PROPRIETAIRE_PAR_DEFAUT
        etat.entites[handle] = champs
        return handle
    end
    function etat.poser(netId, champs)
        etat.netIds[netId] = ajouter(champs)
        return etat.netIds[netId]
    end
    function etat.creer(champs)
        return etat.emettre('entityCreating', ajouter(champs))
    end
    function etat.hash(nom) return sb.env.ShotValidation.joaat(nom) end
    --- Le même hash, comme le rend un natif : entier signé sur 32 bits.
    function etat.signe(nom)
        local h = etat.hash(nom)
        return h >= 0x80000000 and h - 0x100000000 or h
    end
    etat.sb = sb
    return etat
end

local function contient(texte, motif)
    return type(texte) == 'string' and texte:find(motif, 1, true) ~= nil
end

-- ---------------------------------------------------------------- personnages
-- Contenu d'un événement qui vise le personnage d'identifiant id.
local VISANT = {
    giveWeaponEvent = function(id) return { pedId = id, weaponType = 453432689, ammo = 100, givenAsPickup = false } end,
    removeWeaponEvent = function(id) return { pedId = id, weaponType = 453432689 } end,
    removeAllWeaponsEvent = function(id) return { pedId = id } end,
    clearPedTasksEvent = function(id) return { pedId = id, immediately = true } end,
    startProjectileEvent = function(id) return { ownerId = id, projectileHash = 1, weaponHash = 2, targetEntity = 0 } end,
    ptFxEvent = function(id) return { effectHash = 111, assetHash = 222, isOnEntity = true, entityNetId = id } end,
    fireEvent = function(id) return { { { fireId = 3, isEntity = true, entityGlobalId = id } } } end,
}

for nom, donnees in pairs(VISANT) do
    -- Personnage d'un autre joueur (propriétaire 8) : annulé et journalisé.
    local g = charger()
    g.poser(12, { type = PED, proprietaire = 8 })
    T.check(g.emettre(nom, '7', donnees(12)), nom .. ' : personnage d\'un autre joueur : annulé')
    T.equal(#g.journal, 1, nom .. ' : une ligne de journal')
    T.check(contient(g.journal[1], '[gf_core] ' .. nom .. ' refusé pour Joueur7 (id 7) : personnage id=12, proprietaire=8'),
        nom .. ' : journal avec l\'événement, le joueur et le personnage, reçu ' .. tostring(g.journal[1]))

    -- Son propre personnage (propriétaire 7) : laissé passer, sans journal.
    local soi = charger()
    soi.poser(12, { type = PED, proprietaire = 7 })
    T.check(not soi.emettre(nom, '7', donnees(12)), nom .. ' : son propre personnage : laissé passer')
    T.equal(#soi.journal, 0, nom .. ' : son propre personnage : pas de journal')

    -- Personnage inconnu du serveur (clone local de la killcam, pas encore reçu) : laissé passer.
    T.check(not charger().emettre(nom, '7', donnees(12)), nom .. ' : personnage inconnu : laissé passer')

    -- Véhicule d'un autre joueur (armes de véhicule, feux, effets) : laissé passer.
    local vehicule = charger()
    vehicule.poser(12, { type = VEHICULE, proprietaire = 8 })
    T.check(not vehicule.emettre(nom, '7', donnees(12)), nom .. ' : véhicule d\'un autre joueur : laissé passer')

    -- Propriétaire inconnu : laissé passer.
    local sans = charger()
    sans.poser(12, { type = PED, proprietaire = -1 })
    T.check(not sans.emettre(nom, '7', donnees(12)), nom .. ' : sans propriétaire : laissé passer')

    -- Retour arrière : une ligne de config à false laisse passer, sans journal.
    local ouvert = charger({ config = function(c) c.NetGuard[nom] = false end })
    ouvert.poser(12, { type = PED, proprietaire = 8 })
    T.check(not ouvert.emettre(nom, '7', donnees(12)), nom .. ' : config à false : laissé passer')
    T.equal(#ouvert.journal, 0, nom .. ' : config à false : pas de journal')

    -- Expéditeur inconnu : il ne peut pas être « soi-même », donc annulé, sans journal.
    local anonyme = charger()
    anonyme.poser(12, { type = PED, proprietaire = 8 })
    T.check(anonyme.emettre(nom, nil, donnees(12)), nom .. ' : expéditeur absent : annulé')
    T.equal(#anonyme.journal, 0, nom .. ' : expéditeur absent : pas de journal')

    -- Contenu absent ou identifiants invalides : laissés passer, sans erreur.
    T.check(not charger().emettre(nom, '7', nil), nom .. ' : contenu absent : laissé passer')
    local invalide = charger()
    invalide.poser(12, { type = PED, proprietaire = 8 })
    T.check(not invalide.emettre(nom, '7', { pedId = '12', ownerId = '12', entityNetId = '12', isOnEntity = true }),
        nom .. ' : identifiant en chaîne : laissé passer')
    T.check(not invalide.emettre(nom, '7', { pedId = -3, ownerId = 12.5, entityNetId = 0 }),
        nom .. ' : identifiant négatif, fractionnaire ou nul : laissé passer')
    -- Identifiant hors des 13 bits du jeu : jamais lu, même si une entité le porte.
    invalide.poser(9000, { type = PED, proprietaire = 8 })
    T.check(not invalide.emettre(nom, '7', donnees(9000)), nom .. ' : identifiant hors 13 bits : laissé passer')
end

-- ---------------------------------------------------------------- effets et feux
do
    local g = charger()
    g.poser(12, { type = PED, proprietaire = 8 })
    -- Effet ou feu sans entité : rien à viser, donc laissé passer.
    T.check(not g.emettre('ptFxEvent', '7', { effectHash = 1, assetHash = 2, isOnEntity = false, entityNetId = 12 }),
        'effet monde : laissé passer même avec un identifiant')
    T.check(not g.emettre('fireEvent', '7', { { { fireId = 3, isEntity = false, entityGlobalId = 12 } } }),
        'feu sans entité : laissé passer')
    -- Un feu sur soi et un feu sur autrui dans le même message : un seul suffit.
    g.poser(13, { type = PED, proprietaire = 7 })
    T.check(g.emettre('fireEvent', '7', { { { fireId = 3, isEntity = true, entityGlobalId = 13 },
        { fireId = 4, isEntity = true, entityGlobalId = 12 } } }), 'feux mêlés : un feu sur autrui suffit')
    -- Liste de feux sans enveloppe : même décision.
    T.check(g.emettre('fireEvent', '7', { { fireId = 4, isEntity = true, entityGlobalId = 12 } }),
        'liste sans enveloppe, feu sur autrui : annulé')
    T.check(not g.emettre('fireEvent', '7', { { fireId = 3, isEntity = true, entityGlobalId = 13 } }),
        'liste sans enveloppe, feu sur soi : laissé passer')
    T.check(not g.emettre('fireEvent', '7', {}), 'feu vide : laissé passer')
    T.check(not g.emettre('ptFxEvent', '7', { isOnEntity = true }), 'effet sans identifiant : laissé passer')
end

-- ---------------------------------------------------------------- projectiles
do
    local g = charger()
    g.poser(12, { type = PED, proprietaire = 8 })
    T.check(g.emettre('startProjectileEvent', '7', { ownerId = 12, weaponHash = g.signe('WEAPON_RPG') }),
        'roquette d\'un autre joueur : annulée')
    T.check(contient(g.journal[1], 'startProjectileEvent refusé'), 'roquette : journalisée')
    T.check(not g.emettre('startProjectileEvent', '7', { ownerId = 14, weaponHash = g.signe('WEAPON_RPG') }),
        'roquette tirée par un personnage inconnu : laissée passer')

    -- Le joueur tire avec ses propres armes, y compris celles d'un véhicule.
    g.poser(15, { type = PED, proprietaire = 7 })
    T.check(not g.emettre('startProjectileEvent', '7', { ownerId = 15, weaponHash = g.signe('WEAPON_RPG') }),
        'roquette de son propre personnage : laissée passer')
    local v = charger()
    v.poser(12, { type = VEHICULE, proprietaire = 8 })
    T.check(not v.emettre('startProjectileEvent', '7', { ownerId = 12, weaponHash = v.signe('VEHICLE_WEAPON_PLANE_ROCKET') }),
        'arme de véhicule d\'un autre joueur : laissée passer')
end

-- ---------------------------------------------------------------- journal limité
do
    local g = charger()
    g.poser(12, { type = PED, proprietaire = 8 })  -- personnage de 8, visé par 7
    g.poser(14, { type = PED, proprietaire = 7 })  -- personnage de 7, visé par 8
    local function feu(id) return { { { fireId = 3, isEntity = true, entityGlobalId = id } } } end

    for _ = 1, 5 do T.check(g.emettre('fireEvent', '7', feu(12)), 'rafale : chaque feu annulé') end
    T.equal(#g.journal, 1, 'rafale : une seule ligne')
    -- Un autre événement (arme retirée) a sa propre limite.
    g.emettre('removeWeaponEvent', '7', { pedId = 12, weaponType = 1 })
    T.equal(#g.journal, 2, 'chaque événement a sa propre limite')
    -- Un autre joueur a sa propre limite.
    g.emettre('fireEvent', '8', feu(14))
    T.equal(#g.journal, 3, 'chaque joueur a sa propre limite')

    local delai = g.sb.env.Config.NetGuardLogIntervalMs
    g.sb:advance(delai - 1)
    g.emettre('fireEvent', '7', feu(12))
    T.equal(#g.journal, 3, 'avant la fin du délai : pas de ligne')
    g.sb:advance(1)
    g.emettre('fireEvent', '7', feu(12))
    T.equal(#g.journal, 4, 'à la fin du délai : une ligne')
    T.check(contient(g.journal[4], '5 autres'), 'les refus tus sont comptés, reçu ' .. tostring(g.journal[4]))
    T.check(not contient(g.journal[1], 'autres'), 'premier refus : rien à compter')

    g.emettre('fireEvent', '8', feu(14))
    T.equal(#g.journal, 5, 'joueur 8 : son délai est écoulé, nouvelle ligne')
    -- Départ du joueur 7 : sa limite est oubliée, celle de 8 reste.
    g.sb.env.source = 7
    for _, fn in ipairs(g.sb.events.playerDropped or {}) do fn() end
    g.emettre('fireEvent', '8', feu(14))
    T.equal(#g.journal, 5, 'départ de 7 : la limite de 8 reste en place')
    g.emettre('fireEvent', '7', feu(12))
    T.equal(#g.journal, 6, 'départ de 7 : sa limite est oubliée')
end

-- ---------------------------------------------------------------- entités : véhicules
local VERSIONS = { gbbisonhf = '123', keyhawk = '456' }
do
    local g = charger({ versions = VERSIONS })
    local function voiture(modele, population) return { type = VEHICULE, population = population, modele = modele } end

    T.check(not g.creer(voiture(g.signe('gbbisonhf'), MISSION)), 'véhicule de mode : accepté (hash signé)')
    T.check(not g.creer(voiture(g.hash('keyhawk'), MISSION)), 'véhicule du garage : accepté (hash non signé)')
    T.equal(#g.journal, 0, 'véhicules normaux : pas de journal')
    T.check(g.creer(voiture(g.signe('hydra'), MISSION)), 'véhicule hors catalogue : refusé')
    T.check(contient(g.journal[1], 'entityCreating refusé pour Joueur7 (id 7)'), 'véhicule refusé : journalisé')
    T.check(contient(g.journal[1], ('vehicule modele=%d'):format(g.hash('hydra'))),
        'véhicule refusé : modèle dans le journal, reçu ' .. tostring(g.journal[1]))

    -- Jamais un véhicule du décor (circulation, véhicule permanent du jeu), ni une donnée que le serveur n'a pas.
    T.check(not g.creer(voiture(g.signe('hydra'), AMBIANT)), 'circulation : jamais refusée')
    T.check(not g.creer(voiture(g.signe('hydra'), PERMANENT)), 'véhicule permanent du jeu : jamais refusé')
    T.check(not g.creer(voiture(g.signe('hydra'), 0)), 'population inconnue : laissé passer')
    T.check(not g.creer(voiture(g.signe('hydra'), nil)), 'population absente : laissé passer')
    T.check(not g.creer(voiture(0, MISSION)), 'modèle pas encore reçu : laissé passer')
    T.check(not g.creer(voiture(nil, MISSION)), 'modèle illisible : laissé passer')
end

do
    -- Catalogue pas encore publié (gf_vehicles absent) : on ne bloque personne.
    local sans = charger()
    T.check(not sans.creer({ type = VEHICULE, population = MISSION, modele = sans.signe('hydra') }),
        'catalogue absent : laissé passer')
    local vide = charger({ versions = {} })
    T.check(not vide.creer({ type = VEHICULE, population = MISSION, modele = vide.signe('hydra') }),
        'catalogue vide : laissé passer')
    local faux = charger({ versions = 'x' })
    T.check(not faux.creer({ type = VEHICULE, population = MISSION, modele = faux.signe('hydra') }),
        'catalogue illisible : laissé passer')
    -- Le catalogue publié plus tard (redémarrage de gf_vehicles) est relu.
    local g = charger({ versions = VERSIONS })
    T.check(g.creer({ type = VEHICULE, population = MISSION, modele = g.signe('nouvelle') }), 'pas encore au catalogue')
    g.sb.env.GlobalState.gf_vehicle_versions = { nouvelle = '1' }
    g.sb:advance(g.sb.env.Config.NetGuardAllowed.vehiclesCacheMs - 1)
    T.check(g.creer({ type = VEHICULE, population = MISSION, modele = g.signe('nouvelle') }), 'catalogue gardé en mémoire')
    g.sb:advance(1)
    T.check(not g.creer({ type = VEHICULE, population = MISSION, modele = g.signe('nouvelle') }), 'catalogue relu')
    -- Modèle ajouté à la main dans la config.
    local plus = charger({ versions = VERSIONS, config = function(c) c.NetGuardAllowed.vehicles = { 'sultan' } end })
    T.check(not plus.creer({ type = VEHICULE, population = MISSION, modele = plus.signe('sultan') }),
        'modèle de la config : accepté')
    T.check(plus.creer({ type = VEHICULE, population = MISSION, modele = plus.signe('hydra') }),
        'modèle de la config : les autres restent refusés')
end

-- ---------------------------------------------------------------- entités : personnages
do
    local g = charger({ versions = VERSIONS })
    local singe = g.signe('a_c_chimp')
    T.check(g.creer({ type = PED, population = MISSION, modele = singe, joueur = false }), 'personnage étranger : refusé')
    T.check(contient(g.journal[1], ('ped modele=%d'):format(g.hash('a_c_chimp'))), 'personnage refusé : journalisé')
    T.check(not g.creer({ type = PED, population = MISSION, modele = singe, joueur = 1 }),
        'joueur : jamais refusé (natif BOOL rendu 1)')
    T.check(not g.creer({ type = PED, population = MISSION, modele = singe, joueur = true }), 'joueur : jamais refusé')
    T.check(g.creer({ type = PED, population = MISSION, modele = singe, joueur = 0 }), 'BOOL rendu 0 : pas un joueur')
    T.check(not g.creer({ type = PED, population = AMBIANT, modele = singe }), 'piéton du décor : jamais refusé')
    T.check(not g.creer({ type = PED, population = MISSION, modele = 0 }), 'personnage sans modèle : laissé passer')
    for _, modele in ipairs({ 'mp_m_freemode_01', 'mp_f_freemode_01' }) do
        T.check(not g.creer({ type = PED, population = MISSION, modele = g.signe(modele) }),
            'aperçu du Casier (' .. modele .. ') : accepté')
    end
end

-- ---------------------------------------------------------------- entités : objets
do
    local g = charger({ versions = VERSIONS })
    T.check(g.creer({ type = OBJET, script = 'spawnmanager', modele = 5 }), 'objet créé par un script : refusé')
    T.check(contient(g.journal[1], 'objet modele=5'), 'objet refusé : journalisé, reçu ' .. tostring(g.journal[1]))
    T.check(not g.creer({ type = OBJET, script = nil, modele = 5 }), 'objet du jeu (débris, arme au sol) : laissé passer')
    T.check(not g.creer({ type = OBJET, script = '', modele = 5 }), 'objet sans script : laissé passer')
    T.check(not g.creer({ type = OBJET, script = 'gf_thumbs', modele = 5 }), 'studio photo : accepté')
    -- Un modèle illisible ne casse pas la ligne de journal.
    local h = charger()
    T.check(h.creer({ type = OBJET, script = 'spawnmanager', modele = nil }), 'objet sans modèle : refusé')
    T.equal(#h.journal, 1, 'objet sans modèle : journalisé')
    T.check(not g.creer({ type = 0, script = 'spawnmanager' }), 'type inconnu : laissé passer')
end

do
    local g = charger({ versions = VERSIONS })
    -- Entité déjà supprimée : aucun natif appelé, rien d'annulé.
    T.check(not g.emettre('entityCreating', 4242), 'entité disparue : ignorée')
    -- Propriétaire inconnu : refusé, sans journal par joueur.
    T.check(g.creer({ type = VEHICULE, population = MISSION, modele = g.signe('hydra'), proprietaire = -1 }),
        'sans propriétaire : refusé')
    T.equal(#g.journal, 0, 'sans propriétaire : pas de ligne par joueur')

    local ouvert = charger({ versions = VERSIONS, config = function(c) c.NetGuard.entityCreating = false end })
    T.check(not ouvert.creer({ type = VEHICULE, population = MISSION, modele = ouvert.signe('hydra') }),
        'entityCreating : config à false')
    T.equal(#ouvert.journal, 0, 'entityCreating : config à false, pas de journal')
end

T.finish('net_guard_test')
