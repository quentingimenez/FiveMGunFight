-- =============================================================================
--  Tests unitaires du module serveur pur gf_core/apparition.lua.
--  Lancement (depuis la racine du dépôt) : lua5.4 tests/lua/apparition_test.lua
--  Aucune native FiveM n'est appelée : le module est un simple module Lua.
-- =============================================================================

package.path = (os.getenv('GF_ROOT') or '.') .. '/tests/lua/lib/?.lua;' .. package.path
local T = require('assert')
local F = require('fivem')

local CORE = F.root() .. '/server-data/resources/[gunfight]/gf_core/'
dofile(CORE .. 'validation.lua')
dofile(CORE .. 'apparition.lua')

local A = _G.Apparition

local function ordre(champs)
    local o = { x = 100.0, y = 200.0, z = 30.0, protected = true, freeze = true }
    for cle, valeur in pairs(champs or {}) do o[cle] = valeur end
    return o
end

-- ---------------------------------------------------------------- Sans ordre
do
    local s = {}
    T.equal(A.rejeu(s, 1, false), nil, 'aucun ordre : rien à rejouer')
    T.equal(select(2, A.rejeu(s, 1, false)), nil, 'aucun ordre : pas un refus')
    A.actualiser(s, 1, { freeze = false })
    A.observer(s, 1, { x = 100.0, y = 200.0, z = 30.0 }, 100.0)
    T.equal(next(s), nil, 'aucun ordre : aucun suivi créé')
end

-- ---------------------------------------------------------------- Rejeu
do
    local s = {}
    A.ordonner(s, 1, ordre())
    local o, raison = A.rejeu(s, 1, false)
    T.equal(raison, nil, 'jamais vu : pas de refus')
    T.equal(o.protected, false, 'protection actuelle : non')
    T.equal(o.x, 100.0, 'point ordonné')

    o, raison = A.rejeu(s, 1, false)
    T.equal(o, nil, 'deuxième demande refusée')
    T.equal(raison, 'apparition déjà rejouée', 'raison de la deuxième demande')
    A.ordonner(s, 1, ordre())
    T.equal(select(2, A.rejeu(s, 1, false)), 'apparition déjà rejouée', 'un nouvel ordre ne redonne pas de rejeu')
end

do
    local s = {}
    A.ordonner(s, 1, ordre({ protected = false }))
    T.equal(A.rejeu(s, 1, true).protected, true, 'protection actuelle : oui')
end

do -- un joueur ne touche pas au suivi d'un autre
    local s = {}
    A.ordonner(s, 1, ordre())
    A.ordonner(s, 2, ordre({ x = 900.0 }))
    A.observer(s, 1, ordre(), 100.0)
    T.equal(A.rejeu(s, 1, false), nil, 'joueur 1 apparu')
    T.equal(A.rejeu(s, 2, false).x, 900.0, 'joueur 2 jamais vu')
end

-- ---------------------------------------------------------------- Observation
local function refuse(position, distanceMax)
    local s = {}
    A.ordonner(s, 1, ordre())
    A.observer(s, 1, position, distanceMax)
    return select(2, A.rejeu(s, 1, false)) == 'personnage déjà apparu'
end

T.equal(refuse({ x = 100.0, y = 200.0, z = 30.0 }, 100.0), true, 'au point exact')
T.equal(refuse({ x = 200.0, y = 200.0, z = 30.0 }, 100.0), true, 'à la limite')
T.equal(refuse({ x = 200.1, y = 200.0, z = 30.0 }, 100.0), false, 'juste après la limite')
T.equal(refuse({ x = 100.0, y = 200.0, z = 1000.0 }, 100.0), false, 'scène du lobby au-dessus du point')
T.equal(refuse(nil, 100.0), false, 'sans personnage')
T.equal(refuse({ x = 0 / 0, y = 200.0, z = 30.0 }, 100.0), false, 'position invalide')

do -- une apparition vue reste vue, même loin ensuite et après un nouvel ordre
    local s = {}
    A.ordonner(s, 1, ordre())
    A.observer(s, 1, ordre(), 100.0)
    A.observer(s, 1, { x = 9000.0, y = 0.0, z = 0.0 }, 100.0)
    A.ordonner(s, 1, ordre({ x = 5000.0 }))
    local o, raison = A.rejeu(s, 1, false)
    T.equal(o, nil, 'déjà apparu : refus')
    T.equal(raison, 'personnage déjà apparu', 'déjà apparu : raison')
end

-- ---------------------------------------------------------------- Mise à jour
do
    local s, origine = {}, ordre({ armour = 50 })
    A.ordonner(s, 1, origine)
    A.actualiser(s, 1, { freeze = false })
    A.actualiser(s, 1, { weapons = { 'a' } })
    local o = A.rejeu(s, 1, false)
    T.equal(o.freeze, false, 'gel actuel')
    T.equal(o.weapons[1], 'a', 'armes actuelles')
    T.equal(o.armour, 50, 'champ non cité conservé')
    T.equal(origine.freeze, true, 'ordre du mode jamais modifié (gel)')
    T.equal(origine.protected, true, 'ordre du mode jamais modifié (protection)')
end

do -- le dernier ordre remplace entièrement le précédent
    local s = {}
    A.ordonner(s, 1, ordre({ spectator = true, armour = 50 }))
    A.ordonner(s, 1, ordre({ x = 300.0 }))
    local o = A.rejeu(s, 1, false)
    T.equal(o.x, 300.0, 'dernier ordre')
    T.equal(o.spectator, nil, 'champ de l\'ancien ordre oublié')
    T.equal(o.armour, nil, 'armure de l\'ancien ordre oubliée')
end

-- ---------------------------------------------------------------- Propriétés
-- Suites aléatoires à graine fixe : jamais plus d'un rejeu, aucun rejeu après
-- une apparition vue, et la protection rendue est toujours celle demandée.
local GRAINE = 20261202
math.randomseed(GRAINE)
for suite = 1, 300 do
    local s, vue, rejeux = {}, false, 0
    for _ = 1, 30 do
        local tirage = math.random(4)
        if tirage == 1 then
            A.ordonner(s, 1, ordre())
        elseif tirage == 2 then
            local pres = math.random(6) == 1
            A.observer(s, 1, { x = pres and 110.0 or 4000.0, y = 200.0, z = 30.0 }, 100.0)
            vue = vue or (pres and s[1] ~= nil)
        elseif tirage == 3 then
            A.actualiser(s, 1, { protected = math.random(2) == 1, freeze = math.random(2) == 1 })
        else
            local protege = math.random(2) == 1
            local o = A.rejeu(s, 1, protege)
            if o then
                rejeux = rejeux + 1
                if vue or rejeux > 1 or o.protected ~= protege then
                    T.check(false, ('suite %d (graine %d) : vue=%s rejeux=%d'):format(
                        suite, GRAINE, tostring(vue), rejeux))
                end
            end
        end
    end
end
T.check(true, 'propriétés')

T.finish('apparition')
