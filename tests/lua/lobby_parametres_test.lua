-- =============================================================================
--  gf_lobby - Paramètres : liste des touches (module pur touches.lua) et
--  callbacks NUI settingsGet / settingsSet / settingsCrosshair (hub.lua).
--  Lancement (racine du dépôt) : lua5.4 tests/lua/lobby_parametres_test.lua
-- =============================================================================

package.path = (os.getenv('GF_ROOT') or '.') .. '/tests/lua/lib/?.lua;' .. package.path
local T = require('assert')
local F = require('fivem')

local BASE = 'server-data/resources/[gunfight]/'

-- ------------------------------------------------------------------ module pur
local sbTouches = F.sandbox({})
sbTouches:load(BASE .. 'gf_lobby/touches.lua')
local Touches = sbTouches.env.GFTouches

T.equal(type(Touches), 'table', 'GFTouches est une table')

-- Texte brut de GetControlInstructionalButton -> nom affiché de la touche.
do
    local L = Touches.libelle
    T.equal(L('t_E'), 'E', 'touche texte')
    T.equal(L('t_e'), 'E', 'touche texte : toujours en capitales')
    T.equal(L('t_1'), '1', 'touche chiffre')
    T.equal(L('b_1002'), 'TAB', 'touche spéciale : tabulation')
    T.equal(L('b_2000'), 'ESPACE', 'touche spéciale : espace')
    T.equal(L('b_1000'), 'MAJ GAUCHE', 'touche spéciale : majuscule gauche')
    T.equal(L('b_100'), 'CLIC GAUCHE', 'souris : le nom du bouton, pas un pictogramme')
    T.equal(L('b_101'), 'CLIC DROIT', 'souris : clic droit')
    T.equal(L('b_170'), 'F1', 'touche de fonction')

    T.equal(L('b_99999'), nil, 'code spécial inconnu : pas de nom')
    T.equal(L('t_'), nil, 'texte vide : pas de nom')
    T.equal(L('t_' .. string.rep('A', 13)), nil, 'texte trop long : pas de nom')
    T.equal(L('t_A\nB'), nil, 'caractère de contrôle : pas de nom')
    T.equal(L('x_E'), nil, 'préfixe inconnu : pas de nom')
    T.equal(L(''), nil, 'chaîne vide : pas de nom')
    T.equal(L(nil), nil, 'nil : pas de nom')
    T.equal(L(42), nil, 'nombre : pas de nom')
end

-- Ligne de la liste par son libellé.
local function ligne(liste, libelle)
    for _, entree in ipairs(liste) do
        if entree.libelle == libelle then return entree end
    end
    return nil
end

-- Sans résolveur : les touches par défaut du serveur, puis les touches fixes.
do
    local liste = Touches.construire(nil)
    T.equal(#liste, 6, 'six lignes : cinq commandes et le menu pause')
    T.equal(ligne(liste, 'Arme 1').touche, '1', 'défaut : arme 1')
    T.equal(ligne(liste, 'Arme 2').touche, '2', 'défaut : arme 2')
    T.equal(ligne(liste, 'Classement').touche, 'TAB', 'défaut : classement')
    T.equal(ligne(liste, 'Bandage').touche, '3', 'défaut : bandage')
    T.equal(ligne(liste, 'Kevlar').touche, '4', 'défaut : kevlar')
    T.equal(ligne(liste, 'Bandage').mode, 'Attaque de zone', 'bandage : mode précisé')
    T.equal(ligne(liste, 'Arme 1').mode, nil, 'arme 1 : tous les modes')
    T.equal(ligne(liste, 'Menu pause').touche, 'ÉCHAP', 'menu pause : Échap')
    T.equal(ligne(liste, 'Menu pause').fixe, true, 'menu pause : touche fixe')
    T.equal(ligne(liste, 'Arme 1').fixe, false, 'arme 1 : touche modifiable')
    T.equal(liste[#liste].libelle, 'Menu pause', 'les touches fixes ferment la liste')
end

-- Avec résolveur : la touche réglée par le joueur remplace la touche par défaut.
do
    local demandes = {}
    local reglees = { ['+gf_slot1'] = 't_A', ['+gf_scoreboard'] = 'b_1002', ['+gf_bandage'] = 'b_99999', ['+gf_kevlar'] = '' }
    local liste = Touches.construire(function(commande)
        demandes[#demandes + 1] = commande
        return reglees[commande]
    end)
    T.deepEqual(demandes, { '+gf_slot1', '+gf_slot2', '+gf_scoreboard', '+gf_bandage', '+gf_kevlar' },
        'le résolveur est appelé pour chaque commande modifiable, pas pour Échap')
    T.equal(ligne(liste, 'Arme 1').touche, 'A', 'touche réglée par le joueur')
    T.equal(ligne(liste, 'Arme 2').touche, '2', 'aucune réponse : touche par défaut')
    T.equal(ligne(liste, 'Classement').touche, 'TAB', 'touche spéciale reconnue')
    T.equal(ligne(liste, 'Bandage').touche, 'PERSONNALISÉE', 'touche réglée mais sans nom connu : pas la touche par défaut')
    T.equal(ligne(liste, 'Kevlar').touche, '4', 'réponse vide : touche par défaut')
end

-- Un résolveur qui plante ne casse pas la liste.
do
    local ok, liste = pcall(Touches.construire, function() error('natif absent') end)
    T.check(ok, 'résolveur en erreur : aucun plantage')
    if ok then T.equal(ligne(liste, 'Arme 1').touche, '1', 'résolveur en erreur : touche par défaut') end
end

-- La liste suit les ressources qui déclarent les touches (RegisterKeyMapping).
do
    local parCommande = {}
    for _, entree in ipairs(Touches.LISTE) do parCommande[entree.commande] = entree end

    local sbAttack = F.sandbox({ globals = { vector3 = function(x, y, z) return { x = x, y = y, z = z } end } })
    sbAttack:load(BASE .. 'gf_attack/config.lua')
    local objets = 0
    for item, def in pairs(sbAttack.env.Config.Items) do
        objets = objets + 1
        local entree = parCommande['+gf_' .. item]
        T.check(entree ~= nil, 'objet de l\'attaque listé dans les Paramètres : ' .. item)
        if entree then T.equal(entree.defaut, def.key, 'touche par défaut de ' .. item .. ' = gf_attack/config.lua') end
    end
    T.check(objets > 0, 'gf_attack déclare des objets')

    local fichier = assert(io.open(F.root() .. '/' .. BASE .. 'gf_core/config.lua', 'r'))
    local texte = fichier:read('a')
    fichier:close()
    local emplacements = tonumber(texte:match('Config%.WeaponSlots%s*=%s*(%d+)'))
    T.check(emplacements ~= nil, 'gf_core/config.lua : Config.WeaponSlots lisible')
    for i = 1, emplacements or 0 do
        local entree = parCommande['+gf_slot' .. i]
        T.check(entree ~= nil, 'emplacement d\'arme listé dans les Paramètres : ' .. i)
        if entree then T.equal(entree.defaut, tostring(i), 'touche par défaut de l\'emplacement ' .. i) end
    end
    T.check(parCommande['+gf_scoreboard'] ~= nil, 'classement listé dans les Paramètres')
end

-- ------------------------------------------------------------------ hub.lua
local JOAAT = { ['+gf_slot1'] = 11, ['+gf_slot2'] = 12, ['+gf_scoreboard'] = 13, ['+gf_bandage'] = 14, ['+gf_kevlar'] = 15 }
local BOUTONS = { [11] = 't_A', [13] = 'b_1002' }

local function hub()
    local ctx = {
        prefs = { hitmarker = true, killfeed = true, killcam = true },
        appels = {},
        menu = 'started',
        ui = 'started',
        ouvertures = 0,
        natifs = {},
    }
    local function copie()
        return { hitmarker = ctx.prefs.hitmarker, killfeed = ctx.prefs.killfeed, killcam = ctx.prefs.killcam }
    end
    local sb = F.sandbox({
        resource = 'gf_lobby',
        exports = {
            gf_ui = {
                GetPrefs = function() return copie() end,
                SetPref = function(_, cle, valeur)
                    ctx.appels[#ctx.appels + 1] = { cle, valeur }
                    if ctx.prefs[cle] == nil or type(valeur) ~= 'boolean' then return nil end
                    ctx.prefs[cle] = valeur
                    return copie()
                end,
            },
        },
        globals = {
            joaat = function(texte) return JOAAT[texte] or 0 end,
            GetControlInstructionalButton = function(pad, controle, p2)
                ctx.natifs[#ctx.natifs + 1] = { pad, controle, p2 }
                return BOUTONS[controle & 0x7FFFFFFF]
            end,
            GetResourceState = function(nom)
                if nom == 'gf_menu' then return ctx.menu end
                return nom == 'gf_ui' and ctx.ui or 'missing'
            end,
        },
    })
    sb:load(BASE .. 'gf_lobby/touches.lua')
    sb:load(BASE .. 'gf_lobby/hub.lua')
    sb.env.AddEventHandler('gf_menu:openCrosshair', function() ctx.ouvertures = ctx.ouvertures + 1 end)
    return sb, ctx
end

-- settingsGet : préférences de gf_ui, touches réellement réglées, viseur disponible.
do
    local sb, ctx = hub()
    local reponse = sb:nuiCall('settingsGet', {})
    T.equal(type(reponse), 'table', 'settingsGet répond')
    T.equal(reponse.ok, true, 'settingsGet : ok')
    T.deepEqual(reponse.prefs, { hitmarker = true, killfeed = true, killcam = true }, 'settingsGet : préférences de gf_ui')
    T.equal(reponse.viseur, true, 'settingsGet : viseur disponible quand gf_menu tourne')
    T.equal(type(reponse.touches) == 'table' and #reponse.touches, 6, 'settingsGet : six touches')
    T.equal(ligne(reponse.touches, 'Arme 1').touche, 'A', 'settingsGet : touche réglée par le joueur')
    T.equal(ligne(reponse.touches, 'Classement').touche, 'TAB', 'settingsGet : touche spéciale')
    T.equal(ligne(reponse.touches, 'Kevlar').touche, '4', 'settingsGet : touche par défaut')

    -- Natif appelé comme pour une commande RegisterKeyMapping : pad 2, hash | 0x80000000.
    T.equal(#ctx.natifs, 5, 'un appel du natif par commande modifiable')
    for _, appel in ipairs(ctx.natifs) do
        T.equal(appel[1], 2, 'natif : pad 2 (clavier et souris)')
        T.check(appel[2] & 0x80000000 ~= 0, 'natif : hash de commande marqué par 0x80000000')
        T.equal(appel[3], true, 'natif : troisième argument à true')
    end

    ctx.menu = 'stopped'
    T.equal(sb:nuiCall('settingsGet', {}).viseur, false, 'settingsGet : viseur indisponible sans gf_menu')
end

-- settingsSet : un booléen sur une clé courte passe à gf_ui, le reste non.
do
    local sb, ctx = hub()
    local reponse = sb:nuiCall('settingsSet', { key = 'killfeed', value = false })
    T.deepEqual(ctx.appels, { { 'killfeed', false } }, 'settingsSet : transmis à gf_ui:SetPref')
    T.equal(reponse.ok, true, 'settingsSet : ok')
    T.deepEqual(reponse.prefs, { hitmarker = true, killfeed = false, killcam = true }, 'settingsSet : préférences à jour renvoyées')

    for _, corps in ipairs({
        { key = 'killfeed', value = 'non' },
        { key = 'killfeed' },
        { key = 12, value = true },
        { key = string.rep('k', 33), value = true },
        { value = true },
    }) do
        local avant = #ctx.appels
        local refus = sb:nuiCall('settingsSet', corps)
        T.equal(#ctx.appels, avant, 'settingsSet invalide : gf_ui n\'est pas appelé')
        T.equal(type(refus) == 'table' and refus.ok, true, 'settingsSet invalide : la page reçoit quand même une réponse')
        T.deepEqual(refus.prefs, { hitmarker = true, killfeed = false, killcam = true }, 'settingsSet invalide : préférences inchangées renvoyées')
    end

    -- gf_ui arrêté : ses exports ne sont pas appelés, la page garde ses valeurs par défaut.
    ctx.ui = 'stopped'
    local avant = #ctx.appels
    local arret = sb:nuiCall('settingsSet', { key = 'killcam', value = false })
    T.equal(#ctx.appels, avant, 'gf_ui arrêté : SetPref n\'est pas appelé')
    T.deepEqual(arret, { ok = true, prefs = {} }, 'gf_ui arrêté : settingsSet répond sans préférence')
    T.deepEqual(sb:nuiCall('settingsGet', {}).prefs, {}, 'gf_ui arrêté : settingsGet sans préférence')
end

-- settingsCrosshair : demande à gf_menu d'ouvrir son onglet, s'il tourne.
do
    local sb, ctx = hub()
    local reponse = sb:nuiCall('settingsCrosshair', {})
    T.equal(ctx.ouvertures, 1, 'settingsCrosshair : gf_menu:openCrosshair émis')
    T.equal(reponse.ok, true, 'settingsCrosshair : ok')
    T.equal(reponse.ouvert, true, 'settingsCrosshair : ouverture annoncée')

    ctx.menu = 'stopped'
    reponse = sb:nuiCall('settingsCrosshair', {})
    T.equal(ctx.ouvertures, 1, 'settingsCrosshair sans gf_menu : rien n\'est émis')
    T.equal(reponse.ok, true, 'settingsCrosshair sans gf_menu : la page reçoit une réponse')
    T.equal(reponse.ouvert, false, 'settingsCrosshair sans gf_menu : ouverture refusée')
    T.equal(#sb.sent, 0, 'Paramètres : aucun événement serveur')
end

-- gf_ui absent ou en erreur : la page reçoit quand même une réponse complète.
do
    local sb = F.sandbox({ resource = 'gf_lobby' })
    sb:load(BASE .. 'gf_lobby/touches.lua')
    sb:load(BASE .. 'gf_lobby/hub.lua')
    local reponse = sb:nuiCall('settingsGet', {})
    T.equal(type(reponse) == 'table' and reponse.ok, true, 'sans gf_ui : settingsGet répond')
    T.deepEqual(reponse.prefs, {}, 'sans gf_ui : aucune préférence, la page garde ses valeurs par défaut')
    T.equal(#reponse.touches, 6, 'sans natif : touches par défaut')
    T.equal(reponse.viseur, false, 'sans GetResourceState : viseur indisponible')
    T.equal(sb:nuiCall('settingsSet', { key = 'killcam', value = false }).ok, true, 'sans gf_ui : settingsSet répond')
end

T.finish('lobby_parametres')
