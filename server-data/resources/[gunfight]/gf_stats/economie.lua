-- =============================================================================
--  gf_stats - ÉCONOMIE : règles pures des trèfles (sans natif FiveM)
--  Gains, multiplicateur selon le temps de jeu, caisses de test et tirage.
--  Testé par tests/lua/economie_test.lua ; utilisé par trefles.lua.
-- =============================================================================

GFEconomie = {}

-- Gains de base (avant multiplicateur). Ordre de grandeur voulu : environ
-- 5 000 trèfles en une dizaine de parties d'attaque gagnées au multiplicateur
-- x1, en quatre ou cinq au multiplicateur x2,5.
GFEconomie.GAINS = {
    redzone_kill = 5,    -- élimination en redzone
    redzone_win = 200,   -- redzone gagnée (premier du classement)
    attack_kill = 20,    -- élimination en attaque de zone
    attack_win = 500,    -- partie d'attaque de zone gagnée
}

-- Une victoire ne rapporte que face à au moins un autre joueur.
GFEconomie.MIN_JOUEURS_VICTOIRE = 2

-- Multiplicateur selon le temps de jeu continu (secondes).
GFEconomie.PALIERS = {
    { depuis = 0, mult = 1 },
    { depuis = 3600, mult = 1.5 },
    { depuis = 7200, mult = 2 },
    { depuis = 10800, mult = 2.5 },
}

-- Absence au-delà de laquelle le temps de jeu repart de zéro (secondes).
GFEconomie.REPRISE_MAX = 300

-- Une arme déjà possédée gagnée dans une caisse rend cette part du prix.
GFEconomie.PART_REMBOURSEE = 0.5

-- Caisses de test. Les identifiants d'armes sont ceux de gf_core/config.lua
-- (Config.Weapons), une arme par famille de coloris (débloquer une arme donne
-- tous ses coloris) et aucune arme de départ ; poids = chances relatives ;
-- rarete : commun, rare, epique, legendaire (affichage seulement).
GFEconomie.CAISSES = {
    {
        id = 'trefle', label = 'Caisse Trèfle', prix = 1000,
        description = 'Pistolets et mitraillettes pour bien commencer.',
        armes = {
            { id = 'glock19x', poids = 30, rarete = 'commun' },
            { id = 'w1911', poids = 28, rarete = 'commun' },
            { id = 'm10', poids = 18, rarete = 'rare' },
            { id = 'mpa', poids = 12, rarete = 'rare' },
            { id = 'jak12', poids = 8, rarete = 'epique' },
            { id = 'wolfrifle', poids = 4, rarete = 'legendaire' },
        },
    },
    {
        id = 'emeraude', label = 'Caisse Émeraude', prix = 2500,
        description = "Armes VVS et fusils d'assaut.",
        armes = {
            { id = 'px4', poids = 26, rarete = 'commun' },
            { id = 'velvvs', poids = 24, rarete = 'commun' },
            { id = 'scorpionvvs', poids = 20, rarete = 'rare' },
            { id = 'mpxvvs', poids = 15, rarete = 'rare' },
            { id = 'akv9', poids = 10, rarete = 'epique' },
            { id = 'dracovvsgold', poids = 5, rarete = 'legendaire' },
        },
    },
    {
        id = 'royale', label = 'Caisse Royale', prix = 5000,
        description = 'Les armes les plus rares du serveur.',
        armes = {
            { id = 'switchdragon', poids = 28, rarete = 'rare' },
            { id = 'deagledrum', poids = 24, rarete = 'rare' },
            { id = 'scarh', poids = 20, rarete = 'epique' },
            { id = 'augvvsplat', poids = 16, rarete = 'epique' },
            { id = 'skeletonarpred', poids = 8, rarete = 'legendaire' },
            { id = 'fmicrodraco', poids = 4, rarete = 'legendaire' },
        },
    },
}

--- Palier atteint après `secondes` de jeu : index, multiplicateur.
function GFEconomie.palier(secondes)
    secondes = math.max(0, tonumber(secondes) or 0)
    local index = 1
    for i, palier in ipairs(GFEconomie.PALIERS) do
        if secondes >= palier.depuis then index = i end
    end
    return index, GFEconomie.PALIERS[index].mult
end

--- État affiché du multiplicateur : multiplicateur, temps de jeu, début du
--- palier, prochain palier (nil au dernier).
function GFEconomie.etat(secondes)
    secondes = math.max(0, math.floor(tonumber(secondes) or 0))
    local index, mult = GFEconomie.palier(secondes)
    local suivant = GFEconomie.PALIERS[index + 1]
    return {
        mult = mult,
        active = secondes,
        tierStart = GFEconomie.PALIERS[index].depuis,
        nextAt = suivant and suivant.depuis or nil,
        nextMult = suivant and suivant.mult or nil,
    }
end

--- Trèfles réellement gagnés : base × multiplicateur, arrondi.
function GFEconomie.gain(base, mult)
    base, mult = tonumber(base) or 0, tonumber(mult) or 1
    if base <= 0 then return 0 end
    return math.floor(base * mult + 0.5)
end

--- Temps de jeu repris à la connexion : conservé si l'absence est courte.
--- session = { cumul, deconnecteA } (secondes) ou nil.
function GFEconomie.reprise(session, maintenant)
    if type(session) ~= 'table' or not session.deconnecteA then return 0 end
    if maintenant - session.deconnecteA > GFEconomie.REPRISE_MAX then return 0 end
    return math.max(0, session.cumul or 0)
end

-- Don d'un administrateur (commande trefles, panneau F10) : 1 à 1 000 000.
GFEconomie.DON_MAX = 1000000

--- Montant offert par un admin -> entier dans [1, DON_MAX], ou nil.
function GFEconomie.montantOffert(valeur)
    local montant = tonumber(valeur)
    if not montant or montant ~= montant then return nil end
    montant = math.floor(montant)
    if montant < 1 or montant > GFEconomie.DON_MAX then return nil end
    return montant
end

function GFEconomie.caisse(id)
    for _, caisse in ipairs(GFEconomie.CAISSES) do
        if caisse.id == id then return caisse end
    end
    return nil
end

--- Arme tirée dans la caisse ; alea dans [0, 1[.
function GFEconomie.tirer(caisse, alea)
    local total = 0
    for _, arme in ipairs(caisse.armes) do total = total + arme.poids end
    local seuil = math.min(math.max(tonumber(alea) or 0, 0), 0.999999) * total
    for _, arme in ipairs(caisse.armes) do
        seuil = seuil - arme.poids
        if seuil < 0 then return arme end
    end
    return caisse.armes[#caisse.armes]
end

--- Trèfles rendus pour une arme déjà possédée.
function GFEconomie.remboursement(prix)
    return math.floor((tonumber(prix) or 0) * GFEconomie.PART_REMBOURSEE)
end

--- Chances d'une caisse en pourcentage, pour l'affichage.
function GFEconomie.chances(caisse)
    local total = 0
    for _, arme in ipairs(caisse.armes) do total = total + arme.poids end
    local resultat = {}
    for i, arme in ipairs(caisse.armes) do
        resultat[i] = math.floor(arme.poids * 1000 / total + 0.5) / 10
    end
    return resultat
end
