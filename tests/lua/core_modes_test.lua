-- Registre des modes de gf_core : module pur, sans native ni horloge.
package.path = (os.getenv('GF_ROOT') or '.') .. '/tests/lua/lib/?.lua;' .. package.path
local T = require('assert')
local F = require('fivem')

local sb = F.sandbox({})
sb:load('server-data/resources/[gunfight]/gf_core/modes.lua')
local M = sb.env.GfModes

T.equal(type(M), 'table', 'GfModes est une table')
T.equal(type(M.new), 'function', 'GfModes.new existe')
T.equal(type(M.register), 'function', 'GfModes.register existe')
T.equal(type(M.get), 'function', 'GfModes.get existe')
T.equal(type(M.unregisterOwner), 'function', 'GfModes.unregisterOwner existe')
T.equal(type(M.canJoin), 'function', 'GfModes.canJoin existe')
T.equal(type(M.allowDamage), 'function', 'GfModes.allowDamage existe')
T.equal(type(M.all), 'function', 'GfModes.all existe')
T.equal(type(M.countInMode), 'function', 'GfModes.countInMode existe')

local function registre()
    local r = M.new()
    T.deepEqual(r, { defs = {}, owners = {} }, 'new crée defs/owners vides')
    return r
end

local function valide()
    return { label = 'Attaque', bucket = 1, canJoinExport = 'CanJoin' }
end

-- ------------------------------------------------------------ enregistrement
do
    local r = registre()
    local def = valide()
    T.equal(M.register(r, 'attack', def, 'gf_attack'), true, 'enregistrement valide')
    T.equal(M.get(r, 'attack'), def, 'get renvoie la définition')
    T.equal(r.owners.attack, 'gf_attack', 'propriétaire enregistré')
    T.equal(M.register(r, 'redzone', { label = 'Redzone', bucket = 2 }), true, 'définition minimale valide')
    T.equal(r.owners.redzone, '?', 'propriétaire par défaut')
end

-- ------------------------------------------------------------------ refus
do
    local r = registre()
    local function refuse(name, def, message)
        local ok, raison = M.register(r, name, def, 'gf_x')
        T.equal(ok, false, message .. ' refusé')
        T.equal(type(raison), 'string', message .. ' : raison chaîne')
        T.check(#raison > 0, message .. ' : raison non vide')
    end
    refuse(nil, valide(), 'nom nil')
    refuse('', valide(), 'nom vide')
    refuse('1attack', valide(), 'nom commençant par un chiffre')
    refuse('attack-zone', valide(), 'nom avec tiret')
    refuse('attack zone', valide(), 'nom avec espace')
    refuse('attack', nil, 'définition nil')
    refuse('attack', 'def', 'définition chaîne')
    refuse('attack', { bucket = 1 }, 'label absent')
    refuse('attack', { label = '', bucket = 1 }, 'label vide')
    refuse('attack', { label = 5, bucket = 1 }, 'label nombre')
    refuse('attack', { label = 'Attaque' }, 'bucket absent')
    refuse('attack', { label = 'Attaque', bucket = 0 }, 'bucket nul')
    refuse('attack', { label = 'Attaque', bucket = -1 }, 'bucket négatif')
    refuse('attack', { label = 'Attaque', bucket = 1.5 }, 'bucket non entier')
    refuse('attack', { label = 'Attaque', bucket = '1' }, 'bucket chaîne')
    refuse('attack', { label = 'Attaque', bucket = math.huge }, 'bucket infini')
    refuse('attack', { label = 'Attaque', bucket = 1, canJoinExport = 'Can Join' }, 'canJoinExport avec espace')
    refuse('attack', { label = 'Attaque', bucket = 1, canJoinExport = 5 }, 'canJoinExport nombre')
    refuse('attack', { label = 'Attaque', bucket = 1, allowDamageExport = '' }, 'allowDamageExport vide')
    refuse('attack', { label = 'Attaque', bucket = 1, loadout = 'x' }, 'loadout chaîne')
    refuse('attack', { label = 'Attaque', bucket = 1, loadout = {} }, 'loadout vide')
    refuse('attack', { label = 'Attaque', bucket = 1, loadout = { armour = '100' } }, 'armour chaîne')
    refuse('attack', { label = 'Attaque', bucket = 1, loadout = { armour = 100, weapons = {} } }, 'loadout sans armes')
    refuse('attack', { label = 'Attaque', bucket = 1, loadout = { armour = 100, weapons = { {} } } }, 'arme sans nom')
    refuse('attack', { label = 'Attaque', bucket = 1, loadout = { armour = 100, weapons = { { 'WEAPON_X' } } } }, 'arme sans munitions')
    T.equal(M.get(r, 'attack'), nil, 'rien enregistré après les refus')
    T.deepEqual(r.defs, {}, 'defs vide après les refus')
    T.deepEqual(r.owners, {}, 'owners vide après les refus')
end

-- ---------------------------------------------------------- loadout valide
do
    local r = registre()
    local def = {
        label = 'Redzone', bucket = 2,
        loadout = { armour = 100, weapons = { { 'WEAPON_SPECIALCARBINE', 400 } } },
    }
    T.equal(M.register(r, 'redzone', def), true, 'loadout valide accepté')
    T.equal(M.get(r, 'redzone'), def, 'définition avec loadout conservée')
end

-- --------------------------------------------------- remplacement / get / all
do
    local r = registre()
    local def = valide()
    T.equal(M.register(r, 'attack', def, 'gf_attack'), true, 'premier enregistrement')
    local neuf = { label = 'Attaque v2', bucket = 3 }
    T.equal(M.register(r, 'attack', neuf, 'gf_attack_neuf'), true, 'remplacement autorisé')
    T.equal(M.get(r, 'attack'), neuf, 'get renvoie le remplacement')
    T.equal(r.owners.attack, 'gf_attack_neuf', 'propriétaire remplacé')
    T.equal(M.get(r, 'absent'), nil, 'get inconnu renvoie nil')

    T.equal(M.register(r, 'zeta', { label = 'Zeta', bucket = 5 }, 'owner'), true, 'zeta')
    T.equal(M.register(r, 'alpha', { label = 'Alpha', bucket = 6 }, 'owner'), true, 'alpha')
    T.equal(M.register(r, 'mid', { label = 'Mid', bucket = 7 }, 'autre'), true, 'mid')
    local list = M.all(r)
    T.deepEqual((function()
        local names = {}
        for i, entry in ipairs(list) do names[i] = entry.name end
        return names
    end)(), { 'alpha', 'attack', 'mid', 'zeta' }, 'all trié par nom')
    T.equal(list[2].label, 'Attaque v2', 'all copie label')
    T.equal(list[2].bucket, 3, 'all copie bucket')
    T.equal(list[2].canJoinExport, nil, 'all copie superficielle sans canJoinExport nouveau')
    list[2].label = 'modifié'
    T.equal(M.get(r, 'attack').label, 'Attaque v2', 'all renvoie une copie')
end

-- ------------------------------------------------------------ unregisterOwner
do
    local r = registre()
    M.register(r, 'a', valide(), 'owner')
    M.register(r, 'b', valide(), 'owner')
    M.register(r, 'c', valide(), 'autre')
    T.equal(M.unregisterOwner(r, 'absent'), 0, 'owner absent retire 0')
    T.equal(M.unregisterOwner(r, 'owner'), 2, 'owner retire 2 modes')
    T.equal(M.get(r, 'a'), nil, 'a retiré')
    T.equal(M.get(r, 'b'), nil, 'b retiré')
    T.equal(r.owners.a, nil, 'propriétaire de a retiré')
    T.equal(M.get(r, 'c') ~= nil, true, 'c conservé')
    T.equal(M.unregisterOwner(r, 'autre'), 1, 'autre retire 1')
    T.deepEqual(r.defs, {}, 'defs vide après retraits')
    T.deepEqual(r.owners, {}, 'owners vide après retraits')
end

-- --------------------------------------------------------------- canJoin
do
    local r = registre()
    T.equal(M.canJoin(r, 'inconnu'), true, 'mode inconnu sans callback autorise')
    M.register(r, 'libre', { label = 'Libre', bucket = 1 })
    T.equal(M.canJoin(r, 'libre'), true, 'sans export autorise')
    M.register(r, 'oui', { label = 'Oui', bucket = 1, canJoinExport = 'CanJoin' }, 'gf_oui')
    T.equal(r.owners.oui, 'gf_oui', 'propriétaire enregistré à part')
    local appels = 0
    T.equal(M.canJoin(r, 'oui', function(def)
        appels = appels + 1
        T.equal(def.canJoinExport, 'CanJoin', 'export nommé dans le contrat')
        return true
    end), true, 'export true')
    T.equal(appels, 1, 'invocateur appelé une fois')
    T.equal(M.canJoin(r, 'oui', function() return false end), false, 'export false')
    T.equal(M.canJoin(r, 'oui', function() error('boom') end), false, 'erreur d\'export refuse')
    T.equal(M.canJoin(r, 'oui'), true, 'sans invocateur, autorise par prudence')
end

-- ------------------------------------------------------------- allowDamage
do
    local r = registre()
    T.equal(M.allowDamage(r, 'inconnu', 1, 2), true, 'mode inconnu autorise')
    M.register(r, 'libre', { label = 'Libre', bucket = 1 })
    T.equal(M.allowDamage(r, 'libre', 1, 2), true, 'sans export autorise')
    M.register(r, 'oui', { label = 'Oui', bucket = 1, allowDamageExport = 'AllowDamage' }, 'gf_oui')
    T.equal(M.allowDamage(r, 'oui', 1, 2, function() return true end), true, 'export true')
    T.equal(M.allowDamage(r, 'oui', 1, 2, function() return false end), false, 'export false')
    T.equal(M.allowDamage(r, 'oui', 1, 2, function() error('boom') end), true, 'erreur d\'export autorise')
    T.equal(M.allowDamage(r, 'oui', 1, 2), true, 'sans invocateur, autorise par prudence')

    local sender, victim
    T.equal(M.allowDamage(r, 'oui', 7, 9, function(def, source, cible)
        T.equal(def.allowDamageExport, 'AllowDamage', 'export nommé dans le contrat')
        sender, victim = source, cible
        return true
    end), true, 'arguments transmis')
    T.equal(sender, 7, 'sender enregistré')
    T.equal(victim, 9, 'victim enregistré')
end

-- ------------------------------------------------------------- countInMode
-- Nombre de joueurs par mode, sans copier de liste (gf_lobby, audit PS-01).
do
    local joueurs = { [1] = 'attack', [2] = 'attack', [7] = 'redzone', [9] = 'lobby' }
    T.equal(M.countInMode(joueurs, 'attack'), 2, 'deux joueurs en attaque')
    T.equal(M.countInMode(joueurs, 'redzone'), 1, 'un joueur en redzone')
    T.equal(M.countInMode(joueurs, 'inconnu'), 0, 'mode inconnu : zéro')
    T.equal(M.countInMode({}, 'attack'), 0, 'table vide : zéro')
    T.equal(M.countInMode(nil, 'attack'), 0, 'table absente : zéro')
    T.equal(M.countInMode(joueurs, nil), 0, 'mode absent : zéro')
    T.equal(joueurs[1], 'attack', 'la table n est pas modifiée')
end

-- ------------------------------------------- allowDamage : règle en erreur (SEC-24)
do
    local r = registre()
    M.register(r, 'oui', { label = 'Oui', bucket = 1, allowDamageExport = 'AllowDamage' }, 'gf_oui')
    local function plante() error('boom') end

    local autorise, erreur = M.allowDamage(r, 'oui', 1, 2, plante)
    T.equal(autorise, true, 'par défaut, une règle en erreur laisse passer')
    T.check(tostring(erreur):find('boom', 1, true) ~= nil, 'erreur rendue à l\'appelant')

    autorise, erreur = M.allowDamage(r, 'oui', 1, 2, plante, true)
    T.equal(autorise, false, 'refus demandé : une règle en erreur refuse')
    T.check(tostring(erreur):find('boom', 1, true) ~= nil, 'erreur rendue aussi au refus')

    autorise, erreur = M.allowDamage(r, 'oui', 1, 2, function() return false end, false)
    T.equal(autorise, false, 'refus normal de la règle')
    T.equal(erreur, nil, 'refus normal : aucune erreur')

    autorise, erreur = M.allowDamage(r, 'oui', 1, 2, function() return true end, true)
    T.equal(autorise, true, 'le réglage ne change rien à une règle qui marche')
    T.equal(erreur, nil, 'règle qui marche : aucune erreur')

    T.equal(M.allowDamage(r, 'inconnu', 1, 2, plante, true), true, 'sans règle, rien à refuser')
end

T.finish('Registre des modes')
