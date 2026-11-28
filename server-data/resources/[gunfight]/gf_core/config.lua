-- =============================================================================
--  gf_core - CONFIGURATION
--  Tu peux modifier ce fichier sans risque, puis taper "restart gf_core"
--  dans la console du serveur (ou redémarrer le serveur).
-- =============================================================================
Config = {}

-- Apparence des joueurs (personnage masculin multijoueur)
Config.PlayerModel = 'mp_m_freemode_01'

-- Permission des administrateurs (voir server.cfg et ADMIN_IDENTIFIERS dans .env)
Config.AdminAce = 'gunfight.admin'

-- Point d'apparition du lobby (aéroport de Los Santos)
Config.Lobby = { x = -1037.7, y = -2737.9, z = 20.2, heading = 330.0 }

-- Chaque mode de jeu est isolé dans son propre "monde" (routing bucket) :
-- les joueurs du lobby ne voient pas ceux de la redzone, etc.
-- resource = nom de la ressource qui gère ce mode
Config.Modes = {
    lobby   = { bucket = 0, label = 'Lobby' },
    attack  = { bucket = 1, label = 'Attaque de zone', resource = 'gf_attack' },
    redzone = { bucket = 2, label = 'Redzone',         resource = 'gf_redzone' },
}

-- Distance max (mètres) entre tueur et victime pour qu'un kill soit accepté
-- (protection simple contre les faux kills envoyés par un tricheur)
Config.MaxKillDistance = 600.0

-- ---------------------------------------------------------------- Sécurité
-- Véhicule de mode : le client crée le véhicule puis envoie son netId. Le
-- serveur ne le rattache au joueur que si l'entité existe, est un véhicule,
-- lui appartient sur le réseau et se trouve à moins de cette distance.
Config.VehicleBindDistance = 50.0

-- Rate-limits (fenêtre glissante, par joueur). max = nombre d'actions
-- autorisées pendant window millisecondes.
Config.VehicleRateLimit = { max = 5, window = 10000 }
Config.VehicleGoneRateLimit = { max = 5, window = 10000 }
Config.ReadyRateLimit = { max = 1, window = 5000 }

-- Journalisation des refus : au plus un message par joueur et par fenêtre,
-- pour qu'un client qui insiste ne remplisse pas la console.
Config.RefusLogRateLimit = { max = 1, window = 60000 }

-- Garde des state bags : intervalle minimal entre deux signalements d'anomalie
-- pour un même joueur et une même clé (millisecondes). Valeur choisie, non
-- mesurée : elle limite seulement le volume du journal ; le rétablissement de
-- la valeur serveur reste immédiat à chaque écriture.
Config.StateGuard = { reportIntervalMs = 5000 }

-- Créditation des kills : fenêtre (secondes) pendant laquelle le dernier dégât
-- autorisé vu par weaponDamageEvent désigne le tueur. Au-delà, aucun kill
-- n'est crédité (le client ne peut pas fournir lui-même un tueur).
Config.KillCreditWindow = 10

-- Vérifie côté serveur que la victime est bien morte (santé <= 0) avant de
-- traiter une mort. Passe à false si des morts légitimes sont rejetées sur ton
-- serveur (voir docs/evenements-serveur.md).
Config.ValidateDeathHealth = true

-- La mort n'est signalée qu'UNE fois par le client (baseevents), parfois avant
-- que la santé à 0 soit arrivée au serveur (mort écrasé par un véhicule). La
-- vérification est alors refaite toutes les delayMs, au plus tries fois. Après
-- le dernier essai, la mort est traitée sans kill crédité : sinon le joueur ne
-- réapparaîtrait jamais.
Config.DeathConfirm = { tries = 8, delayMs = 250 }

-- Multi-kills : délai max (secondes) entre deux kills pour enchaîner
-- DOUBLÉ, TRIPLÉ, QUADRUPLÉ, QUINTUPLÉ... (remis à zéro si tu meurs)
Config.MultiKillWindow = 6

-- Collisions entre véhicules désactivées (pas de « pit » entre joueurs)
Config.DisableVehicleCollisions = true

-- Régénération naturelle de la vie (false = pas de régénération, plus "gunfight")
Config.HealthRegen = false

-- ---------------------------------------------------------------------------
-- Armes au choix (Attaque de zone : chaque joueur choisit 2 armes avant la manche)
--
-- Catalogue de toutes les armes connues du serveur. Plus tard, le système de
-- caisses ajoutera des armes customisées (components = accessoires, tint =
-- couleur) que chaque joueur pourra gagner. Pour l'instant, tout le monde
-- possède les armes de Config.StarterWeapons.
--   name       : nom GTA de l'arme
--   label      : nom affiché dans le menu
--   category   : catégorie affichée dans le menu
--   ammo       : munitions données
--   components : (optionnel) accessoires GTA, ex. { 'COMPONENT_AT_SCOPE_MEDIUM' }
--   tint       : (optionnel) couleur de l'arme (0 à 7)
-- ---------------------------------------------------------------------------
Config.Weapons = {
    special     = { name = 'WEAPON_SPECIALCARBINE', label = 'Carabine spéciale',   category = 'Fusil d\'assaut', ammo = 300 },
    appistol    = { name = 'WEAPON_APPISTOL',       label = 'Pistolet perforant',  category = 'Pistolet',        ammo = 96 },
    ghostfair = { name = 'WEAPON_GHOSTFAIR', label = 'Ghost Fair Honey Badger', category = 'Mitraillette', ammo = 360 },
    revenant15 = { name = 'WEAPON_REVENANT15', label = 'Revenant 15', category = 'Fusil d\'assaut', ammo = 300 },
    akfemvvsblue = { name = 'WEAPON_AKFEMVVSBLUE', label = 'AKFEMVVSBLUE', category = 'Fusil d\'assaut', ammo = 300 },
    akfemvvsgreen = { name = 'WEAPON_AKFEMVVSGREEN', label = 'AKFEMVVSGREEN', category = 'Fusil d\'assaut', ammo = 300 },
    akfemvvsorange = { name = 'WEAPON_AKFEMVVSORANGE', label = 'AKFEMVVSORANGE', category = 'Fusil d\'assaut', ammo = 300 },
    akfemvvspink = { name = 'WEAPON_AKFEMVVSPINK', label = 'AKFEMVVSPINK', category = 'Fusil d\'assaut', ammo = 300 },
    akfemvvspurple = { name = 'WEAPON_AKFEMVVSPURPLE', label = 'AKFEMVVSPURPLE', category = 'Fusil d\'assaut', ammo = 300 },
    akfemvvsyellow = { name = 'WEAPON_AKFEMVVSYELLOW', label = 'AKFEMVVSYELLOW', category = 'Fusil d\'assaut', ammo = 300 },
    angel9vvsblue = { name = 'WEAPON_ANGEL9VVSBLUE', label = 'ANGEL9 BLUE', category = 'Mitraillette', ammo = 360 },
    angel9vvsgreen = { name = 'WEAPON_ANGEL9VVSGREEN', label = 'ANGEL9 GREEN', category = 'Mitraillette', ammo = 360 },
    angel9vvsorange = { name = 'WEAPON_ANGEL9VVSORANGE', label = 'ANGEL9 ORANGE', category = 'Mitraillette', ammo = 360 },
    angel9vvspink = { name = 'WEAPON_ANGEL9VVSPINK', label = 'ANGEL9 PINK', category = 'Mitraillette', ammo = 360 },
    angel9vvspurple = { name = 'WEAPON_ANGEL9VVSPURPLE', label = 'ANGEL9 PURPLE', category = 'Mitraillette', ammo = 360 },
    angel9vvsyellow = { name = 'WEAPON_ANGEL9VVSYELLOW', label = 'ANGEL9 YELLOW', category = 'Mitraillette', ammo = 360 },
    arpfemvvsblue = { name = 'WEAPON_ARPFEMVVSBLUE', label = 'ARPFEMBLUE', category = 'Fusil d\'assaut', ammo = 300 },
    arpfemvvsgreen = { name = 'WEAPON_ARPFEMVVSGREEN', label = 'ARPFEMGREEN', category = 'Fusil d\'assaut', ammo = 300 },
    arpfemvvspink = { name = 'WEAPON_ARPFEMVVSPINK', label = 'ARPFEMPINK', category = 'Fusil d\'assaut', ammo = 300 },
    arpfemvvspurple = { name = 'WEAPON_ARPFEMVVSPURPLE', label = 'ARPFEMPURPLE', category = 'Fusil d\'assaut', ammo = 300 },
    arpfemvvsred = { name = 'WEAPON_ARPFEMVVSRED', label = 'ARPFEMRED', category = 'Fusil d\'assaut', ammo = 300 },
    bfshottyblue = { name = 'WEAPON_BFSHOTTYBLUE', label = 'BFSHOTTYBLUE', category = 'Fusil à pompe', ammo = 60 },
    bfshottygreen = { name = 'WEAPON_BFSHOTTYGREEN', label = 'BFSHOTTYGREEN', category = 'Fusil à pompe', ammo = 60 },
    bfshottyorange = { name = 'WEAPON_BFSHOTTYORANGE', label = 'BFSHOTTYORANGE', category = 'Fusil à pompe', ammo = 60 },
    bfshottypink = { name = 'WEAPON_BFSHOTTYPINK', label = 'BFSHOTTYPINK', category = 'Fusil à pompe', ammo = 60 },
    bfshottypurple = { name = 'WEAPON_BFSHOTTYPURPLE', label = 'BFSHOTTYPURPLE', category = 'Fusil à pompe', ammo = 60 },
    bfshottyyellow = { name = 'WEAPON_BFSHOTTYYELLOW', label = 'BFSHOTTYYELLOW', category = 'Fusil à pompe', ammo = 60 },
    cutievvsblue = { name = 'WEAPON_CUTIEVVSBLUE', label = 'CUTIEVVSBLUE', category = 'Mitraillette', ammo = 360 },
    cutievvsorange = { name = 'WEAPON_CUTIEVVSORANGE', label = 'CUTIEVVSORANGE', category = 'Mitraillette', ammo = 360 },
    cutievvspink = { name = 'WEAPON_CUTIEVVSPINK', label = 'CUTIEVVSPINK', category = 'Mitraillette', ammo = 360 },
    gkitfem17blue = { name = 'WEAPON_GKITFEM17BLUE', label = 'GKITFEM17BLUE', category = 'Pistolet', ammo = 96 },
    gkitfem17green = { name = 'WEAPON_GKITFEM17GREEN', label = 'GKITFEM17GREEN', category = 'Pistolet', ammo = 96 },
    gkitfem17pink = { name = 'WEAPON_GKITFEM17PINK', label = 'GKITFEM17PINK', category = 'Pistolet', ammo = 96 },
    gkitfem17purple = { name = 'WEAPON_GKITFEM17PURPLE', label = 'GKITFEM17PURPLE', category = 'Pistolet', ammo = 96 },
    gkitfem17yellow = { name = 'WEAPON_GKITFEM17YELLOW', label = 'GKITFEM17YELLOW', category = 'Pistolet', ammo = 96 },
    mtzfemblue = { name = 'WEAPON_MTZFEMBLUE', label = 'MTZFEMBLUE', category = 'Fusil d\'assaut', ammo = 300 },
    mtzfemgreen = { name = 'WEAPON_MTZFEMGREEN', label = 'MTZFEMGREEN', category = 'Fusil d\'assaut', ammo = 300 },
    mtzfemorange = { name = 'WEAPON_MTZFEMORANGE', label = 'MTZFEMORANGE', category = 'Fusil d\'assaut', ammo = 300 },
    mtzfempink = { name = 'WEAPON_MTZFEMPINK', label = 'MTZFEMPINK', category = 'Fusil d\'assaut', ammo = 300 },
    mtzfempurple = { name = 'WEAPON_MTZFEMPURPLE', label = 'MTZFEMPURPLE', category = 'Fusil d\'assaut', ammo = 300 },
    queenbee16blue = { name = 'WEAPON_QUEENBEE16BLUE', label = 'QUEENBEE16 BLUE', category = 'Fusil d\'assaut', ammo = 300 },
    queenbee16green = { name = 'WEAPON_QUEENBEE16GREEN', label = 'QUEENBEE16 GREEN', category = 'Fusil d\'assaut', ammo = 300 },
    queenbee16honey = { name = 'WEAPON_QUEENBEE16HONEY', label = 'QUEENBEE16 HONEY', category = 'Fusil d\'assaut', ammo = 300 },
    queenbee16pink = { name = 'WEAPON_QUEENBEE16PINK', label = 'QUEENBEE16 PINK', category = 'Fusil d\'assaut', ammo = 300 },
    queenbee16purple = { name = 'WEAPON_QUEENBEE16PURPLE', label = 'QUEENBEE16 PURPLE', category = 'Fusil d\'assaut', ammo = 300 },
    queenbee16white = { name = 'WEAPON_QUEENBEE16WHITE', label = 'QUEENBEE16 WHITE', category = 'Fusil d\'assaut', ammo = 300 },
    queenbee16yellow = { name = 'WEAPON_QUEENBEE16YELLOW', label = 'QUEENBEE16 YELLOW', category = 'Fusil d\'assaut', ammo = 300 },
    vvsmpxqblue = { name = 'WEAPON_VVSMPXQBLUE', label = 'MPXQUEEN BLUE', category = 'Fusil d\'assaut', ammo = 300 },
    vvsmpxqgreen = { name = 'WEAPON_VVSMPXQGREEN', label = 'MPXQUEEN GREEN', category = 'Fusil d\'assaut', ammo = 300 },
    vvsmpxqorange = { name = 'WEAPON_VVSMPXQORANGE', label = 'MPXQUEEN ORANGE', category = 'Fusil d\'assaut', ammo = 300 },
    vvsmpxqpink = { name = 'WEAPON_VVSMPXQPINK', label = 'MPXQUEEN PINK', category = 'Fusil d\'assaut', ammo = 300 },
    vvsmpxqpurple = { name = 'WEAPON_VVSMPXQPURPLE', label = 'MPXQUEEN PURPLE', category = 'Fusil d\'assaut', ammo = 300 },
    vvsmpxqrose = { name = 'WEAPON_VVSMPXQROSE', label = 'MPXQUEEN ROSE', category = 'Fusil d\'assaut', ammo = 300 },
    vvsmpxqyellow = { name = 'WEAPON_VVSMPXQYELLOW', label = 'MPXQUEEN YELLOW', category = 'Fusil d\'assaut', ammo = 300 },
    scarh = { name = 'WEAPON_SCARH', label = 'SCAR-H', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '8469f6df31811840' },
    dbcarrot = { name = 'WEAPON_DBCARROT', label = 'DB Carrot', category = 'Fusil à pompe', ammo = 60, thumbVersion = 'c94c79e5e57665c5' },
    rrc3_achromic = { name = 'WEAPON_RRC3_ACHROMIC', label = 'RRC3 Achromic', category = 'Mitraillette', ammo = 360, thumbVersion = '0fb3a9508b99534f' },
    wolfrifle = { name = 'WEAPON_WOLFRIFLE', label = 'Wolf Rifle', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '95aaacdbe2494bd3' },
    winterdrumred = { name = 'WEAPON_WINTERDRUMRED', label = 'Winter Drum Rouge', category = 'Fusil à pompe', ammo = 60, thumbVersion = '1f2c24e1a532531c' },
    p1911kt = { name = 'WEAPON_P1911KT', label = 'Pink 1911 Kt', category = 'Pistolet', ammo = 96, thumbVersion = '5eaaf9fcd3531c58' },
    p941 = { name = 'WEAPON_P941', label = 'Pink 941 Psl', category = 'Pistolet', ammo = 96, thumbVersion = '803854dd66436421' },
    pmp9 = { name = 'WEAPON_PMP9', label = 'Pink B&T Mp9', category = 'Mitraillette', ammo = 360, thumbVersion = '1c15620eb5a7a4b2' },
    pm4a1 = { name = 'WEAPON_PM4A1', label = 'Pink Colt M4A1', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a4b563ad41725cb1' },
    pglock17c = { name = 'WEAPON_PGLOCK17C', label = 'Pink Glock 17C', category = 'Pistolet', ammo = 96, thumbVersion = '30f3817a6f817da2' },
    pg19 = { name = 'WEAPON_PG19', label = 'Pink Glock 19', category = 'Pistolet', ammo = 96, thumbVersion = '941b07aa9970fd58' },
    phk45 = { name = 'WEAPON_PHK45', label = 'Pink Hk45', category = 'Pistolet', ammo = 96, thumbVersion = '7d564eaf0c7e3f36' },
    pm4 = { name = 'WEAPON_PM4', label = 'Pink M4 Sandsm', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '58f8db32b134eb1b' },
    fmicrodraco = { name = 'WEAPON_FMICRODRACO', label = 'Pink Microdraco', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '7c5a30b337fa0ddc' },
    pmk14 = { name = 'WEAPON_PMK14', label = 'Pink Mk14', category = 'Précision', ammo = 60, thumbVersion = 'ab26ac1b6f082b60' },
    pmk181 = { name = 'WEAPON_PMK181', label = 'Pink Mk18 M1', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '3d1be43e29da01cb' },
    psp320 = { name = 'WEAPON_PSP320', label = 'Pink P320 Rxp', category = 'Pistolet', ammo = 96, thumbVersion = 'a96cdd700154c609' },
    pscar = { name = 'WEAPON_PSCAR', label = 'Pink Scar-H', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'fd4633fe51fbf20e' },
    spas12 = { name = 'WEAPON_SPAS12', label = 'Pink Spas-12', category = 'Fusil à pompe', ammo = 60, thumbVersion = '2fe392dab4a27983' },
    pxds9 = { name = 'WEAPON_PXDS9', label = 'Pink Xds9', category = 'Pistolet', ammo = 96, thumbVersion = 'f354edf66c22603d' },
    akv9 = { name = 'WEAPON_AKV9', label = 'Akv9 Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '2cb1a16669ed5e2e' },
    augvvsblack = { name = 'WEAPON_AUGVVSBLACK', label = 'Aug Black Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '71723e6bac789e7a' },
    augvvsblue = { name = 'WEAPON_AUGVVSBLUE', label = 'Aug Pink Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'cdf7edb7992e8922' },
    augvvsblue2 = { name = 'WEAPON_AUGVVSBLUE2', label = 'Aug Light Blue Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '42dc215d7e503f28' },
    augvvsgold = { name = 'WEAPON_AUGVVSGOLD', label = 'Aug Gold Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '1cb692a79402382f' },
    augvvsgreen = { name = 'WEAPON_AUGVVSGREEN', label = 'Aug Green Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '251a965e5d7518c7' },
    augvvsorange = { name = 'WEAPON_AUGVVSORANGE', label = 'augvvsorange', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'eb2e3e3bdeed8f61' },
    augvvspink = { name = 'WEAPON_AUGVVSPINK', label = 'Aug Pink Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '9bffe99037d5c398' },
    augvvsplat = { name = 'WEAPON_AUGVVSPLAT', label = 'Aug Platinum Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '5c576b133ddaa509' },
    augvvspurple = { name = 'WEAPON_AUGVVSPURPLE', label = 'Aug Purple Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'd7fb8f1c2da0dd8e' },
    augvvsred = { name = 'WEAPON_AUGVVSRED', label = 'Aug Red Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'e97be48d4129e937' },
    augvvsrose = { name = 'WEAPON_AUGVVSROSE', label = 'Aug Rosegold Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '3c2bf4a334603cbb' },
    blackarp = { name = 'WEAPON_BLACKARP', label = 'Arp Drum Black Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a6bf73ce47ad6457' },
    blue2arp = { name = 'WEAPON_BLUE2ARP', label = 'Arp Blue2 Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '05daf6fb130b8557' },
    bluearp = { name = 'WEAPON_BLUEARP', label = 'Arp Drum Blue Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a968ecae0a1bd552' },
    cx9_smg = { name = 'WEAPON_CX9_SMG', label = 'Cx9 Vvs Gold', category = 'Mitraillette', ammo = 360, thumbVersion = '6961d6fc60bcfdeb' },
    deagledrum = { name = 'WEAPON_DEAGLEDRUM', label = 'Deagle Drum', category = 'Pistolet', ammo = 96, thumbVersion = '2b04ed3aa24b2996' },
    deagledrumblack = { name = 'WEAPON_DEAGLEDRUMBLACK', label = 'Deagle Drum Black Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '70e3c0ef3cba58bb' },
    deagledrumblue = { name = 'WEAPON_DEAGLEDRUMBLUE', label = 'Deagle Drum Blue Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'f72059786bb810fb' },
    deagledrumblue2 = { name = 'WEAPON_DEAGLEDRUMBLUE2', label = 'Deagle Drum Blue2 Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'b771391e31379655' },
    deagledrumgreen = { name = 'WEAPON_DEAGLEDRUMGREEN', label = 'Deagle Drum Green Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'cf70b4ebe4bd78e5' },
    deagledrumorange = { name = 'WEAPON_DEAGLEDRUMORANGE', label = 'Deagle Drum Orange Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'a439649ae71fdbb6' },
    deagledrumpink = { name = 'WEAPON_DEAGLEDRUMPINK', label = 'Deagle Drum Pink Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'acdd2931fcf181da' },
    deagledrumplat = { name = 'WEAPON_DEAGLEDRUMPLAT', label = 'Deagle Drum Plat Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'c5ee164cabc9218a' },
    deagledrumpurple = { name = 'WEAPON_DEAGLEDRUMPURPLE', label = 'Deagle Drum Purple Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '78493f472bbc06f6' },
    deagledrumred = { name = 'WEAPON_DEAGLEDRUMRED', label = 'Deagle Drum Red Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '139805fac29b5559' },
    deagledrumrose = { name = 'WEAPON_DEAGLEDRUMROSE', label = 'Deagle Drum Rose Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '7ae599b8d4db64f8' },
    dracovvsblack = { name = 'WEAPON_DRACOVVSBLACK', label = 'Draco Black Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '3a123893e010c11b' },
    dracovvsblue = { name = 'WEAPON_DRACOVVSBLUE', label = 'Draco Blue Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '3333d29b5769660a' },
    dracovvsblue2 = { name = 'WEAPON_DRACOVVSBLUE2', label = 'Draco Blue2 Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '39c36f488e4683d0' },
    dracovvsgold = { name = 'WEAPON_DRACOVVSGOLD', label = 'Draco Gold Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'e54d31e61cf420f8' },
    dracovvsgreen = { name = 'WEAPON_DRACOVVSGREEN', label = 'Draco Green Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a4df0d1e17c918ac' },
    dracovvsorange = { name = 'WEAPON_DRACOVVSORANGE', label = 'Draco Orange Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '06900f79922370e2' },
    dracovvspink = { name = 'WEAPON_DRACOVVSPINK', label = 'Draco Pink Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '29cbf42b553d965d' },
    dracovvsplat = { name = 'WEAPON_DRACOVVSPLAT', label = 'Draco Platinum Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '05606bd70169aba9' },
    dracovvspurple = { name = 'WEAPON_DRACOVVSPURPLE', label = 'Draco Purple Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'dc408e1d715fb34a' },
    dracovvsred = { name = 'WEAPON_DRACOVVSRED', label = 'Draco Red Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '5d94c4617dd3d2c2' },
    dracovvsrose = { name = 'WEAPON_DRACOVVSROSE', label = 'Draco Rosegold Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '01cbfb60a742a822' },
    g18_appistol = { name = 'WEAPON_G18_APPISTOL', label = 'G18 Gold Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '6dbc5cceeb334cea' },
    g18black = { name = 'WEAPON_G18BLACK', label = 'G18 Black Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'de0f054f9beb98e1' },
    g18blue = { name = 'WEAPON_G18BLUE', label = 'G18 Blue Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '75734447c0a76ec2' },
    g18blue2 = { name = 'WEAPON_G18BLUE2', label = 'G18 Blue2 Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'bacc1ce7f1db6e7b' },
    g18green = { name = 'WEAPON_G18GREEN', label = 'G18 Green Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '929c0719538fc787' },
    g18orange = { name = 'WEAPON_G18ORANGE', label = 'G18 Orange Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '9b67ad7b75fd0135' },
    g18pink = { name = 'WEAPON_G18PINK', label = 'G18 Pink Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '28a96ef9f5c9403c' },
    g18purple = { name = 'WEAPON_G18PURPLE', label = 'G18 Purple Vvs', category = 'Pistolet', ammo = 96, thumbVersion = 'e2304c17de2f47f1' },
    g18red = { name = 'WEAPON_G18RED', label = 'G18 Red Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '47a0711317b3ba7f' },
    g26v2 = { name = 'WEAPON_G26V2', label = 'G26Drum Gold Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = '41ad74f58dc6edf1' },
    g26vvsblack = { name = 'WEAPON_G26VVSBLACK', label = 'G26Drum Black Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = '928280acf25f0bfb' },
    g26vvsblue = { name = 'WEAPON_G26VVSBLUE', label = 'G26Drum Blue Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = 'ff61a46a06da63ec' },
    g26vvsblue2 = { name = 'WEAPON_G26VVSBLUE2', label = 'G26Drum Blue2 Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = '2e6127c83e6b78ad' },
    g26vvsgreen = { name = 'WEAPON_G26VVSGREEN', label = 'G26Drum Green Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = 'd642f1e5a1e0928f' },
    g26vvsorange = { name = 'WEAPON_G26VVSORANGE', label = 'G26Drum Orange Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = '48705fe06aeedc9a' },
    g26vvspink = { name = 'WEAPON_G26VVSPINK', label = 'G26Drum Pink Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = '175de96b8ff20132' },
    g26vvspurple = { name = 'WEAPON_G26VVSPURPLE', label = 'G26Drum Purple Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = '5f57a4a4adddc810' },
    g26vvsred = { name = 'WEAPON_G26VVSRED', label = 'G26Drum Purple Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = '0d4e33f2bf45019a' },
    g26vvsyellow = { name = 'WEAPON_G26VVSYELLOW', label = 'G26Drum Yellow Vvs Laser', category = 'Pistolet', ammo = 96, thumbVersion = '0f16f9f2dcf37186' },
    gdrumvvs = { name = 'WEAPON_GDRUMVVS', label = 'Gswitch Drum Gold Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '0a095ce516395770' },
    greenarp = { name = 'WEAPON_GREENARP', label = 'Arp Drum Green Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '496338fc4a3a48ed' },
    haha74u = { name = 'WEAPON_HAHA74U', label = '74U Vvs Gold', category = 'Mitraillette', ammo = 360, thumbVersion = '6a0df43d70cb6275' },
    hk33vvs = { name = 'WEAPON_HK33VVS', label = 'Hk33 Gold Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '9636d689a239f73c' },
    hk33vvsblue = { name = 'WEAPON_HK33VVSBLUE', label = 'Hk33 Blue Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '89038cbc4aef6ad6' },
    hk33vvsblue2 = { name = 'WEAPON_HK33VVSBLUE2', label = 'Hk33 Blue2 Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a7b40593be17081a' },
    hk33vvsgreen = { name = 'WEAPON_HK33VVSGREEN', label = 'Hk33 Green Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '497b0ce38774a9ed' },
    hk33vvsorange = { name = 'WEAPON_HK33VVSORANGE', label = 'Hk33 Orange Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'db90129603233338' },
    hk33vvspink = { name = 'WEAPON_HK33VVSPINK', label = 'Hk33 Pink Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a85a1b15e1313e83' },
    hk33vvspurple = { name = 'WEAPON_HK33VVSPURPLE', label = 'Hk33 Purple Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '74517e0942524f89' },
    hk33vvsred = { name = 'WEAPON_HK33VVSRED', label = 'Hk33 Red Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'dd3ad7228e9dff48' },
    jak12 = { name = 'WEAPON_JAK12', label = 'Jak12 Vvs', category = 'Fusil à pompe', ammo = 60, thumbVersion = 'da63670b3b6487b4' },
    m10 = { name = 'WEAPON_M10', label = 'M10 Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = '1cee13bea2ec0f12' },
    mp5vvs = { name = 'WEAPON_MP5VVS', label = 'Mp5 Gold Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = 'a63d1418fcd71fa2' },
    mp5vvsblack = { name = 'WEAPON_MP5VVSBLACK', label = 'Mp5 Black Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = '1e6e68601efa1ce3' },
    mp5vvsblue = { name = 'WEAPON_MP5VVSBLUE', label = 'Mp5 Blue Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = '7391f54c2eb975bd' },
    mp5vvsblue2 = { name = 'WEAPON_MP5VVSBLUE2', label = 'Mp5 Blue2 Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = '923bef5e5318dfe9' },
    mp5vvsgreen = { name = 'WEAPON_MP5VVSGREEN', label = 'Mp5 Green Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = '4be09b297d5f4d5a' },
    mp5vvspink = { name = 'WEAPON_MP5VVSPINK', label = 'Mp5 Pink Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = '9b8a9f174e1d3b18' },
    mp5vvspurple = { name = 'WEAPON_MP5VVSPURPLE', label = 'Mp5 Purple Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = 'bb0272a00427dd53' },
    mp5vvsred = { name = 'WEAPON_MP5VVSRED', label = 'Mp5 Red Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = '296ce538593f302f' },
    mpa = { name = 'WEAPON_MPA', label = 'Mpa Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = 'b1966fc2fe7a4af8' },
    mpxvvs = { name = 'WEAPON_MPXVVS', label = 'Mpx Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '3200036cd64c2de7' },
    orangearp = { name = 'WEAPON_ORANGEARP', label = 'Arp Orange Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a1da905dcd59e1da' },
    pinkarp = { name = 'WEAPON_PINKARP', label = 'Arp Drum Pink Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'f088ef1af9c0a94f' },
    purplearp = { name = 'WEAPON_PURPLEARP', label = 'Arp Drum Purple Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '9ed308fa1e4b5f77' },
    redarp = { name = 'WEAPON_REDARP', label = 'Arp Drum Red', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'e7bf091d4f16cadb' },
    rkvvs = { name = 'WEAPON_RKVVS', label = 'Renetti Kit Vvs', category = 'Pistolet', ammo = 96, thumbVersion = '27ecd63b7c9ff12a' },
    scorpionvvs = { name = 'WEAPON_SCORPIONVVS', label = 'Scorpion Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = '21b8f0c394b04fa0' },
    skeletonarp = { name = 'WEAPON_SKELETONARP', label = 'Arp Skeleton Gold Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'f760fdaa1136fd7d' },
    skeletonarpblack = { name = 'WEAPON_SKELETONARPBLACK', label = 'Arp Skeleton Black Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '2c68dcddd13f6344' },
    skeletonarpblue = { name = 'WEAPON_SKELETONARPBLUE', label = 'Arp Skeleton Blue Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '3ff6cbfd203b02c7' },
    skeletonarpblue2 = { name = 'WEAPON_SKELETONARPBLUE2', label = 'Arp Skeleton Blue2 Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '282b4295a7104d60' },
    skeletonarpgreen = { name = 'WEAPON_SKELETONARPGREEN', label = 'Arp Skeleton Green Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '32dcbc3ef2aedeb2' },
    skeletonarporange = { name = 'WEAPON_SKELETONARPORANGE', label = 'Arp Skeleton Orange Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'ad5b40e6fd767641' },
    skeletonarppink = { name = 'WEAPON_SKELETONARPPINK', label = 'Arp Skeleton Pink Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a603342d7bf63d72' },
    skeletonarppurple = { name = 'WEAPON_SKELETONARPPURPLE', label = 'Arp Skeleton Purple Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'edbaead7e8908c6c' },
    skeletonarpred = { name = 'WEAPON_SKELETONARPRED', label = 'Arp Skeleton Red Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'f36cdf875eecbe1c' },
    sos = { name = 'WEAPON_SOS', label = 'Pump Shotgun Vvs', category = 'Fusil à pompe', ammo = 60, thumbVersion = '30ead0f50107f114' },
    switchblack = { name = 'WEAPON_SWITCHBLACK', label = 'Switch Vvs Black', category = 'Pistolet', ammo = 96, thumbVersion = '7b9ee66f36c5051a' },
    switchblue = { name = 'WEAPON_SWITCHBLUE', label = 'Switch Vvs Blue', category = 'Pistolet', ammo = 96, thumbVersion = '76298b3f7f49a8c6' },
    switchblue2 = { name = 'WEAPON_SWITCHBLUE2', label = 'Switch Vvs Blue2', category = 'Pistolet', ammo = 96, thumbVersion = '98bd62adf7cc50c6' },
    switchcartel = { name = 'WEAPON_SWITCHCARTEL', label = 'Switch Vvs Cartel', category = 'Pistolet', ammo = 96, thumbVersion = '5a53506f544d06c9' },
    switchdragon = { name = 'WEAPON_SWITCHDRAGON', label = 'Switch Vvs Dragon', category = 'Pistolet', ammo = 96, thumbVersion = '6e5d1a33b3cbcb78' },
    switchgreen = { name = 'WEAPON_SWITCHGREEN', label = 'Switch Vvs Green', category = 'Pistolet', ammo = 96, thumbVersion = 'e230a2d63b3612d3' },
    switchorange = { name = 'WEAPON_SWITCHORANGE', label = 'Switch Vvs Orange', category = 'Pistolet', ammo = 96, thumbVersion = '38dd61ce2f29cbc0' },
    switchpurple = { name = 'WEAPON_SWITCHPURPLE', label = 'Switch Vvs Purple', category = 'Pistolet', ammo = 96, thumbVersion = 'ec2c3d5adb8292ae' },
    switchred = { name = 'WEAPON_SWITCHRED', label = 'Switch Vvs Red', category = 'Pistolet', ammo = 96, thumbVersion = 'f36c5b1763d12d29' },
    switchwhite = { name = 'WEAPON_SWITCHWHITE', label = 'Switch Vvs White', category = 'Pistolet', ammo = 96, thumbVersion = 'cd68c2d7faa971dc' },
    switchyellow = { name = 'WEAPON_SWITCHYELLOW', label = 'Switch Vvs Yellow', category = 'Pistolet', ammo = 96, thumbVersion = '1563b045484fc618' },
    velvvs = { name = 'WEAPON_VELVVS', label = 'Vel46 Vvs', category = 'Mitraillette', ammo = 360, thumbVersion = 'cc6aed8fdf49ff57' },
    yellowarp = { name = 'WEAPON_YELLOWARP', label = 'Arp Drum Yellow Vvs', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'd64369b0c4a2aa52' },
    w1911 = { name = 'WEAPON_1911', label = '1911', category = 'Pistolet', ammo = 96, thumbVersion = 'afb8873312985e5d' },
    w223arpistol = { name = 'WEAPON_223ARPISTOL', label = '223 Ar Pistol', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'c018ba9e922bd689' },
    blackmicrodraco = { name = 'WEAPON_BLACKMICRODRACO', label = 'Blackmicrodraco', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '2ccb7b54f56eaacb' },
    bluearp762 = { name = 'WEAPON_BLUEARP762', label = 'Bluearp762', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'b874d3607b3e09b2' },
    glock17 = { name = 'WEAPON_GLOCK17', label = 'Glock17', category = 'Pistolet', ammo = 96, thumbVersion = '848f52762047ab86' },
    glock17blueswitch = { name = 'WEAPON_GLOCK17BLUESWITCH', label = 'G17 Blueswitch', category = 'Pistolet', ammo = 96, thumbVersion = 'fb54c4f1918d102c' },
    glock17gen3switch = { name = 'WEAPON_GLOCK17GEN3SWITCH', label = 'G17 Gen3Switch', category = 'Pistolet', ammo = 96, thumbVersion = 'bd539eee49d2e15b' },
    glock17gen4switch = { name = 'WEAPON_GLOCK17GEN4SWITCH', label = 'G17 Gen4Switch', category = 'Pistolet', ammo = 96, thumbVersion = 'ccdc23000acfbf7d' },
    glock17gen5switch = { name = 'WEAPON_GLOCK17GEN5SWITCH', label = 'G17 Gen5Switch', category = 'Pistolet', ammo = 96, thumbVersion = 'de81505011516c34' },
    glock17greyswitch = { name = 'WEAPON_GLOCK17GREYSWITCH', label = 'G17 Greyswitch', category = 'Pistolet', ammo = 96, thumbVersion = '070b039113f176cd' },
    glock17redswitch = { name = 'WEAPON_GLOCK17REDSWITCH', label = 'G17 Redswitch', category = 'Pistolet', ammo = 96, thumbVersion = 'ec78b99b43bce896' },
    glock18c = { name = 'WEAPON_GLOCK18C', label = 'Glock18C', category = 'Pistolet', ammo = 96, thumbVersion = '2b0f09eb03173b16' },
    glock19gen5 = { name = 'WEAPON_GLOCK19GEN5', label = 'G19 Gen5', category = 'Pistolet', ammo = 96, thumbVersion = '51667e1d791cf458' },
    glock19gen5switch = { name = 'WEAPON_GLOCK19GEN5SWITCH', label = 'G19 Gen5Switch', category = 'Pistolet', ammo = 96, thumbVersion = '35a8a9a95760abd8' },
    glock19x = { name = 'WEAPON_GLOCK19X', label = 'G19X', category = 'Pistolet', ammo = 96, thumbVersion = '88763d77a628e34e' },
    glock19xb = { name = 'WEAPON_GLOCK19XB', label = 'G19Xb', category = 'Pistolet', ammo = 96, thumbVersion = '0e82a21db8b83fb6' },
    glock21gen5 = { name = 'WEAPON_GLOCK21GEN5', label = 'G21 Gen5', category = 'Pistolet', ammo = 96, thumbVersion = '92de8589243b075a' },
    glock22 = { name = 'WEAPON_GLOCK22', label = 'Glock22', category = 'Pistolet', ammo = 96, thumbVersion = '8ada4b417aa90f9e' },
    glock26switch = { name = 'WEAPON_GLOCK26SWITCH', label = 'Glock26Switch', category = 'Pistolet', ammo = 96, thumbVersion = '6301119e58bd9d68' },
    glock40 = { name = 'WEAPON_GLOCK40', label = 'Glock40', category = 'Pistolet', ammo = 96, thumbVersion = 'ad09325e6654ac37' },
    glock45 = { name = 'WEAPON_GLOCK45', label = 'G45', category = 'Pistolet', ammo = 96, thumbVersion = '4d794b6fbd025df1' },
    glockcamo = { name = 'WEAPON_GLOCKCAMO', label = 'Glockcamo', category = 'Pistolet', ammo = 96, thumbVersion = '1c8431de3c0ccd73' },
    illegalglock43x = { name = 'WEAPON_ILLEGALGLOCK43X', label = 'Illegal G43X', category = 'Pistolet', ammo = 96, thumbVersion = '94219060d55f1ed9' },
    microdraco = { name = 'WEAPON_MICRODRACO', label = 'Draco', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '85a6f21bd7e7f221' },
    px4 = { name = 'WEAPON_PX4', label = 'Px4', category = 'Pistolet', ammo = 96, thumbVersion = '1c8c6a6aef7c3797' },
    sigp365x = { name = 'WEAPON_SIGP365X', label = 'Sigp365X', category = 'Pistolet', ammo = 96, thumbVersion = '75934e89dc9cd2b3' },
    wtarp = { name = 'WEAPON_WTARP', label = 'Wtarp', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a87e736621027823' },
    zpap92 = { name = 'WEAPON_ZPAP92', label = 'Wood Zpap92', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '61c4270251fe088f' },
    rm3inchcustomtan = { name = 'WEAPON_RM3INCHCUSTOMTAN', label = 'Semi-3 Inch Arp Custom Tan', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'f603fb58d9c9ed16' },
    rm300blkcustom = { name = 'WEAPON_RM300BLKCUSTOM', label = 'Semi-300 Blk Custom', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '0141218030dbcb4c' },
    rm4incharpbinary = { name = 'WEAPON_RM4INCHARPBINARY', label = '4 Inch Arp Binary Trigger', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'f0c9ee63d494cc89' },
    rm4incharpblue = { name = 'WEAPON_RM4INCHARPBLUE', label = 'Semi-4 Inch Arp Blue', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'b2450b63e483578c' },
    rm4inchfullyarp = { name = 'WEAPON_RM4INCHFULLYARP', label = '4 Inch Arp Full Automatic', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '584c6cd242cb2ed0' },
    rm15incharpcstm = { name = 'WEAPON_RM15INCHARPCSTM', label = 'Ar15 Custom', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'c29fd666141cfddf' },
    rmdracopistol = { name = 'WEAPON_RMDRACOPISTOL', label = 'Semi-Draco Pistol', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'e994cc7fbac32325' },
    rmfn509 = { name = 'WEAPON_RMFN509', label = 'Fn 509', category = 'Pistolet', ammo = 96, thumbVersion = 'ca2afbd67a66613b' },
    rmg40incognito = { name = 'WEAPON_RMG40INCOGNITO', label = 'G40 Gen4 Incognito', category = 'Pistolet', ammo = 96, thumbVersion = 'c131580487993fad' },
    rmg19xcustom = { name = 'WEAPON_RMG19XCUSTOM', label = 'G19X Custom', category = 'Pistolet', ammo = 96, thumbVersion = 'de56b279ff90c809' },
    rmg45custom = { name = 'WEAPON_RMG45CUSTOM', label = 'G45 Custom', category = 'Pistolet', ammo = 96, thumbVersion = '2c59b725a30a3253' },
    rmg17 = { name = 'WEAPON_RMG17', label = 'G17', category = 'Pistolet', ammo = 96, thumbVersion = '4f245a143de2fd41' },
    rmg17gen3 = { name = 'WEAPON_RMG17GEN3', label = 'G17 Gen3', category = 'Pistolet', ammo = 96, thumbVersion = 'f403dc02a9cabc7d' },
    rmg17gen5 = { name = 'WEAPON_RMG17GEN5', label = 'G17 Gen5', category = 'Pistolet', ammo = 96, thumbVersion = 'feda1b81dbe1c023' },
    rmg17cstmsw = { name = 'WEAPON_RMG17CSTMSW', label = 'G17 Sai Switch', category = 'Pistolet', ammo = 96, thumbVersion = 'b95403adaf0d801f' },
    rmg19fdegen4 = { name = 'WEAPON_RMG19FDEGEN4', label = 'G19 Fde Gen4', category = 'Pistolet', ammo = 96, thumbVersion = 'c2ea4a3e16aaffcc' },
    rmg19gen4 = { name = 'WEAPON_RMG19GEN4', label = 'G19 Gen4', category = 'Pistolet', ammo = 96, thumbVersion = '6adab2869c64c67c' },
    rmg20gen5switch = { name = 'WEAPON_RMG20GEN5SWITCH', label = 'G20 Gen5 Switch', category = 'Pistolet', ammo = 96, thumbVersion = '3449159f85ccf75f' },
    rmg22gen5switch = { name = 'WEAPON_RMG22GEN5SWITCH', label = 'rmg22gen5switch', category = 'Pistolet', ammo = 96, thumbVersion = 'e2b30b6294494361' },
    rmg23gen5switch = { name = 'WEAPON_RMG23GEN5SWITCH', label = 'G23 Gen5 Switch', category = 'Pistolet', ammo = 96, thumbVersion = '406d22387edca699' },
    rmg27gen5switch = { name = 'WEAPON_RMG27GEN5SWITCH', label = 'G27 Gen5 Switch', category = 'Pistolet', ammo = 96, thumbVersion = '5b71243f75fb0fb1' },
    rmg40camoswitch = { name = 'WEAPON_RMG40CAMOSWITCH', label = 'G40 Camo Switch', category = 'Pistolet', ammo = 96, thumbVersion = 'b3e759b3138297a9' },
    rmg40cstmsw = { name = 'WEAPON_RMG40CSTMSW', label = 'rmg40cstmsw', category = 'Pistolet', ammo = 96, thumbVersion = 'f50f5d236ee75577' },
    rmg43xswitch = { name = 'WEAPON_RMG43XSWITCH', label = 'G43X Switch', category = 'Pistolet', ammo = 96, thumbVersion = '5455d9c519a90d93' },
    rmillegaldraco = { name = 'WEAPON_RMILLEGALDRACO', label = 'Illegal Micro Draco', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '1c0aa84d9f1b7d41' },
    rmmicrodraco = { name = 'WEAPON_RMMICRODRACO', label = 'Semi-Micro Draco', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '60a3aede548b744e' },
    rmmossberg500 = { name = 'WEAPON_RMMOSSBERG500', label = 'Mossber G-500', category = 'Fusil à pompe', ammo = 60, thumbVersion = '6ea5ab21c0be2020' },
    rmpsadagger = { name = 'WEAPON_RMPSADAGGER', label = 'Psa Dagger', category = 'Pistolet', ammo = 96, thumbVersion = '21f3da20b48e9ae8' },
    rmsentinelnine = { name = 'WEAPON_RMSENTINELNINE', label = 'Sentinel Nine', category = 'Pistolet', ammo = 96, thumbVersion = '2debecb850e1bdbf' },
    rmtti2011 = { name = 'WEAPON_RMTTI2011', label = 'Taran Tactical 2011', category = 'Pistolet', ammo = 96, thumbVersion = 'dd40898d33d7b211' },
    blackkayslimeswitch = { name = 'WEAPON_BLACKKAYSLIMESWITCH', label = 'BlackKaySlimeSwitch', category = 'Pistolet', ammo = 96, thumbVersion = 'be7677852ed76157' },
    blackflagar = { name = 'WEAPON_BLACKFLAGAR', label = 'BlackFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '9be4faa7f5775efd' },
    bluekayslimeswitch = { name = 'WEAPON_BLUEKAYSLIMESWITCH', label = 'BlueKaySlimeSwitch', category = 'Pistolet', ammo = 96, thumbVersion = '6158bcc318e747c2' },
    blueflagar = { name = 'WEAPON_BLUEFLAGAR', label = 'BlueFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '36cd2fbc7d22d469' },
    greenflagar = { name = 'WEAPON_GREENFLAGAR', label = 'GreenFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '26a9dea6f9ea1227' },
    limegreenkayslimeswitch = { name = 'WEAPON_LIMEGREENKAYSLIMESWITCH', label = 'LIMEGREENKaySlimeSwitch', category = 'Pistolet', ammo = 96, thumbVersion = 'bf25db3f0a46d442' },
    orangeflagar = { name = 'WEAPON_ORANGEFLAGAR', label = 'OrangeFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'acbed4ffd0ddfb12' },
    pinkflagar = { name = 'WEAPON_PINKFLAGAR', label = 'PinkFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '021a8a5942c89ae9' },
    purplekayslimeswitch = { name = 'WEAPON_PURPLEKAYSLIMESWITCH', label = 'PURPLEKaySlimeSwitch', category = 'Pistolet', ammo = 96, thumbVersion = '2a7716a5409334a4' },
    purpleflagar = { name = 'WEAPON_PURPLEFLAGAR', label = 'PurpleFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '820f90df3c179135' },
    redkayslimeswitch = { name = 'WEAPON_REDKAYSLIMESWITCH', label = 'REDKaySlimeSwitch', category = 'Pistolet', ammo = 96, thumbVersion = 'b8fdc91f9e91d974' },
    redflagar = { name = 'WEAPON_REDFLAGAR', label = 'RedFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'd644b0f713693db7' },
    whiteflagar = { name = 'WEAPON_WHITEFLAGAR', label = 'WhiteFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '5de3a5fcc27fe4aa' },
    yellowkayslimeswitch = { name = 'WEAPON_YELLOWKAYSLIMESWITCH', label = 'YELLOWKaySlimeSwitch', category = 'Pistolet', ammo = 96, thumbVersion = '2fbdbeeeec99184e' },
    yellowflagar = { name = 'WEAPON_YELLOWFLAGAR', label = 'YellowFlagAr', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '920e331ed3ac98a8' },
    bigdrakey = { name = 'WEAPON_BIGDRAKEY', label = 'Bigmamadrakey', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '62d063c72fdff4b1' },
    renzsmg = { name = 'WEAPON_RENZSMG', label = 'Bigmg', category = 'Mitrailleuse', ammo = 400, thumbVersion = '99d82f45ad518ab4' },
    switchyswitch = { name = 'WEAPON_SWITCHYSWITCH', label = 'Drummiswitchy', category = 'Pistolet', ammo = 96, thumbVersion = '2824526831dde362' },
    cb = { name = 'WEAPON_CB', label = 'Ghost Combat 17', category = 'Pistolet', ammo = 96, thumbVersion = '025692284930f3c1' },
    glock20 = { name = 'WEAPON_GLOCK20', label = 'Glock 20', category = 'Pistolet', ammo = 96, thumbVersion = 'e1feb0ca336543e5' },
    hhmp40 = { name = 'WEAPON_HHMP40', label = 'Hotheadmp40', category = 'Mitraillette', ammo = 360, thumbVersion = 'ae612621083efc2e' },
    hhswitch = { name = 'WEAPON_HHSWITCH', label = 'Hotheadswitch', category = 'Pistolet', ammo = 96, thumbVersion = 'b8da633b798c920f' },
    breeshg17 = { name = 'WEAPON_BREESHG17', label = 'Rcbreeshg17', category = 'Pistolet', ammo = 96, thumbVersion = '922d214a81761d1e' },
    dyceswitch = { name = 'WEAPON_DYCESWITCH', label = 'Rcdyceswitch', category = 'Pistolet', ammo = 96, thumbVersion = '078cd6f964f9f75c' },
    wockglassg17 = { name = 'WEAPON_WOCKGLASSG17', label = 'Rcwockglassglock17', category = 'Pistolet', ammo = 96, thumbVersion = 'c1cdc416ea0010d0' },
    glassmp5 = { name = 'WEAPON_GLASSMP5', label = 'Renzglassmp5', category = 'Mitraillette', ammo = 360, thumbVersion = '12105e353f10000f' },
    moneyak12 = { name = 'WEAPON_MONEYAK12', label = 'Renzmoneyak12', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '66ee8ca35bb23e81' },
    rcm4 = { name = 'WEAPON_RCM4', label = 'Renzreflectm4', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '559c82de18728c85' },
    rc4incharp = { name = 'WEAPON_RC4INCHARP', label = 'Renzs4Incharp', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'e82e9f9406226751' },
    rcar15 = { name = 'WEAPON_RCAR15', label = 'Renzsar15', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'ab0fd0affcc06f7f' },
    rcberetta = { name = 'WEAPON_RCBERETTA', label = 'Renzsberetta', category = 'Mitraillette', ammo = 360, thumbVersion = 'e123ec9a852896d2' },
    rcbigak = { name = 'WEAPON_RCBIGAK', label = 'Renzsreflectak', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '9bb643a9cdd585cb' },
    rcscar = { name = 'WEAPON_RCSCAR', label = 'Renzsreflectscar', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'a59e097321db48c2' },
    rcscorpion = { name = 'WEAPON_RCSCORPION', label = 'Renzsreflectscorpion', category = 'Mitraillette', ammo = 360, thumbVersion = 'f8116d8244ad5166' },
    testcg = { name = 'WEAPON_TESTCG', label = 'Renztestcg', category = 'Pistolet', ammo = 96, thumbVersion = '58facc26bc0cd8ac' },
    wireak74u = { name = 'WEAPON_WIREAK74U', label = 'Renzwireak74U', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '0f85d9a4e171c81a' },
    wirearp = { name = 'WEAPON_WIREARP', label = 'Renzwirearp', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'e053b101d499a922' },
    wireasval = { name = 'WEAPON_WIREASVAL', label = 'Renzwireasval', category = 'Mitraillette', ammo = 360, thumbVersion = '2869c36d61225731' },
    wireaug = { name = 'WEAPON_WIREAUG', label = 'Renzwireaugfixed', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '7b282468cc4d861b' },
    wireg18 = { name = 'WEAPON_WIREG18', label = 'Renzwireg18', category = 'Pistolet', ammo = 96, thumbVersion = '22e029b827eeaf60' },
    wiregen5 = { name = 'WEAPON_WIREGEN5', label = 'renzwiregen5', category = 'Pistolet', ammo = 96, thumbVersion = 'e470de7726636361' },
    wiresig = { name = 'WEAPON_WIRESIG', label = 'Renzwiresig', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'd825e280dfc5a196' },
    akfrost = { name = 'WEAPON_AKFROST', label = 'Akfrost', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '620afe340cbf215a' },
    boneper = { name = 'WEAPON_BONEPER', label = 'Boneper', category = 'Précision', ammo = 60, thumbVersion = 'ed8da17100b91ceb' },
    candyak = { name = 'WEAPON_CANDYAK', label = 'Candyak', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '4f99f00cb2628d89' },
    chainsaw = { name = 'WEAPON_CHAINSAW', label = 'Chainsaw', category = 'Spéciale', ammo = 120, thumbVersion = '277888122fe44c1d' },
    desertpurple = { name = 'WEAPON_DESERTPURPLE', label = 'Desertpurple', category = 'Pistolet', ammo = 96, thumbVersion = '9d000509d4fcfb78' },
    m4ginger = { name = 'WEAPON_M4GINGER', label = 'M4Ginger', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '83becd006a78638f' },
    noellauncher = { name = 'WEAPON_NOELLAUNCHER', label = 'Noellauncher', category = 'Spéciale', ammo = 120, thumbVersion = '3d3254e6e35437ee' },
    pumpkin = { name = 'WEAPON_PUMPKIN', label = 'Pumpkin Rifle', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'b0d6691cac656640' },
    revolvervamp = { name = 'WEAPON_REVOLVERVAMP', label = 'Revolvervamp', category = 'Pistolet', ammo = 96, thumbVersion = 'fceee5002b246e52' },
    spiderak = { name = 'WEAPON_SPIDERAK', label = 'Spiderak', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '55bde76944b246fb' },
    akbadboy = { name = 'WEAPON_AKBADBOY', label = 'Akbadboy', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'fa9027ecf8dc1469' },
    akbombon = { name = 'WEAPON_AKBOMBON', label = 'Akbombon', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '80e3948e2f11beed' },
    akcupid = { name = 'WEAPON_AKCUPID', label = 'Akcupid', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'ba8bd1cf3287197c' },
    aklovenote = { name = 'WEAPON_AKLOVENOTE', label = 'Aklovenote', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '4229c80e531003f7' },
    aklover = { name = 'WEAPON_AKLOVER', label = 'Aklover', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '929280458579fef0' },
    m4lover = { name = 'WEAPON_M4LOVER', label = 'M4Lover', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '9aa98c469e0bae33' },
    m4rose = { name = 'WEAPON_M4ROSE', label = 'M4Rose', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'd8c9f2de125f4301' },
    pblackval = { name = 'WEAPON_PBLACKVAL', label = 'Pblackval', category = 'Pistolet', ammo = 96, thumbVersion = '068bfdf9f8b3de07' },
    pval = { name = 'WEAPON_PVAL', label = 'Pval', category = 'Pistolet', ammo = 96, thumbVersion = '9e892c753d455ddf' },
    rose = { name = 'WEAPON_ROSE', label = 'Rose', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '65ca243430ff5efa' },
    akpaj = { name = 'WEAPON_AKPAJ', label = 'Akpaj', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = 'cd9f1b392ea68f47' },
    bullpaj = { name = 'WEAPON_BULLPAJ', label = 'Bullpaj', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '8c76141592f299c9' },
    shotpaj = { name = 'WEAPON_SHOTPAJ', label = 'Shotpaj', category = 'Fusil à pompe', ammo = 60, thumbVersion = 'd4d0e775d2f74c27' },
    smgpaj = { name = 'WEAPON_SMGPAJ', label = 'Smgpaj', category = 'Mitraillette', ammo = 360, thumbVersion = 'b70d98dc622aa2c9' },
    watergun = { name = 'WEAPON_WATERGUN', label = 'watergun', category = 'Pistolet', ammo = 96, thumbVersion = '1d43ffa09c3bfdf2' },
    waterpistol = { name = 'WEAPON_WATERPISTOL', label = 'waterpistol', category = 'Spéciale', ammo = 120, thumbVersion = '39fea94cb96b5502' },
    waterpump = { name = 'WEAPON_WATERPUMP', label = 'waterpump', category = 'Fusil à pompe', ammo = 60, thumbVersion = '53c44310012aabcd' },
    watershotgun = { name = 'WEAPON_WATERSHOTGUN', label = 'watershotgun', category = 'Fusil à pompe', ammo = 60, thumbVersion = '453cd4baadcf1488' },
    watersmg = { name = 'WEAPON_WATERSMG', label = 'watersmg', category = 'Mitraillette', ammo = 360, thumbVersion = 'a69c2e9ed035c9db' },
    sunak = { name = 'WEAPON_SUNAK', label = 'sunak', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '7cb6cbd8af337842' },
    sunchaser = { name = 'WEAPON_SUNCHASER', label = 'sunchaser', category = 'Fusil à pompe', ammo = 60, thumbVersion = '4d6f076b12a8cce5' },
    sunpistol = { name = 'WEAPON_SUNPISTOL', label = 'sunpistol', category = 'Pistolet', ammo = 96, thumbVersion = '42eb48e68a8d5b20' },
    sunsmg = { name = 'WEAPON_SUNSMG', label = 'sunsmg', category = 'Mitraillette', ammo = 360, thumbVersion = 'dac3b911fa39614f' },
    an94 = { name = 'WEAPON_AN94', label = 'An-94', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '16666026d3e8d9bc' },
    asval = { name = 'WEAPON_ASVAL', label = 'Asval4', category = 'Mitraillette', ammo = 360, thumbVersion = '279c726f3432bdc9' },
    bizon = { name = 'WEAPON_BIZON', label = 'Bizon4', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '6a8fc49e94c76795' },
    dragunov = { name = 'WEAPON_DRAGUNOV', label = 'Dragunov4', category = 'Précision', ammo = 60, thumbVersion = '2e3c9aaa31c34151' },
    famas = { name = 'WEAPON_FAMAS', label = 'Famas4', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '80a3faf5f3fc466e' },
    resonant = { name = 'WEAPON_RESONANT', label = 'Resonant4', category = 'Fusil d\'assaut', ammo = 300, thumbVersion = '0ebc6efd6aff95b9' },
}

-- Armes que tout le monde possède dès le départ (identifiants de Config.Weapons)
Config.StarterWeapons = { 'special', 'appistol' }

-- Choix par défaut si le joueur ne choisit rien
Config.DefaultSelection = { 'special', 'appistol' }

-- Nombre d'armes à choisir et gilet pare-balles donné avec
Config.SelectionCount = 2

-- Changement d'arme : la roue de GTA est désactivée. Les touches 1, 2...
-- sortent l'arme choisie en 1re, 2e... position (modifiable par chaque joueur
-- dans Paramètres > Raccourcis clavier > FiveM).
Config.WeaponSlots = 2
Config.SelectionArmour = 100

-- Équipements fixes (Redzone). armour = gilet pare-balles (0 à 100). Noms des armes :
-- https://wiki.rage.mp/index.php?title=Weapons (colonne "Name")
Config.Loadouts = {
    attack = {
        armour = 100,
        weapons = {
            { 'WEAPON_SPECIALCARBINE', 300 },
            { 'WEAPON_APPISTOL', 72 },
        },
    },
    redzone = {
        armour = 100,
        weapons = {
            { 'WEAPON_SPECIALCARBINE', 400 },
            { 'WEAPON_APPISTOL', 72 },
        },
    },
}

-- ---------------------------------------------------------------------------
-- Validation des tirs (côté serveur, module pur shot_validation.lua)
-- enabled : active la vérification des dégâts reçus par weaponDamageEvent.
-- alwaysAllowed : armes toujours autorisées, même hors loadout (poings).
-- forbidden : dégâts toujours refusés entre joueurs, loadout ou non :
--   explosions (arme donnée par un tricheur, véhicule qui saute) et chocs de
--   véhicule (écrasement, percussion). Les explosions elles-mêmes sont aussi
--   annulées par explosionEvent.
-- damageCaps : par nom d'arme, plafonds de dégâts { body = n, head = n }.
--   LAISSE VIDE tant que le chantier C6 n'a pas extrait les valeurs de
--   weapons.meta : ne jamais inventer de chiffre.
-- fireIntervals : par nom d'arme, millisecondes entre deux tirs.
--   LAISSE VIDE tant que le chantier C6 n'a pas extrait les valeurs de
--   weapons.meta : ne jamais inventer de chiffre.
-- headComponents : composants GTA comptés comme « tête ». À confirmer en jeu.
-- networkToleranceMs : tolérance sur l'horodatage réseau des tirs.
-- ---------------------------------------------------------------------------
Config.ShotValidation = {
    enabled = true,
    alwaysAllowed = { 'WEAPON_UNARMED' },
    forbidden = { 'WEAPON_EXPLOSION', 'WEAPON_RUN_OVER_BY_CAR', 'WEAPON_RAMMED_BY_CAR' },
    damageCaps = {},
    fireIntervals = {},
    headComponents = { 20 },
    networkToleranceMs = 50,
}
