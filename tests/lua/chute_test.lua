-- =============================================================================
--  Test de gf_core/chute.lua : pas de dégâts de chute (Config.FallDamage = false).
--  Les multiplicateurs de dégâts de chute passent à 0 et la hauteur de chute
--  mortelle devient hors d'atteinte ; Config.FallDamage = true laisse le jeu.
--  Lancement : lua5.4 tests/lua/chute_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local env = setmetatable({}, { __index = _G })
assert(loadfile(root .. '/server-data/resources/[gunfight]/gf_core/chute.lua', 't', env))()
local appliquer = assert(env.GFChute and env.GFChute.appliquer, 'GFChute.appliquer absent')

local appels = {}
local natifs = {
    SetFallDamageMultiplier = function(v) appels.multiplicateur = v end,
    SetFallDamageLandOnFootMultiplier = function(v) appels.pieds = v end,
    SetPlayerKillFallHeight = function(v) appels.hauteur = v end,
}

appliquer({ FallDamage = false }, natifs)
assert(appels.multiplicateur == 0.0, 'aucun dégât de chute')
assert(appels.pieds == 0.0, 'aucun dégât à la réception sur les pieds')
assert(appels.hauteur and appels.hauteur >= 10000.0, 'aucune chute mortelle')

appels = {}
appliquer({ FallDamage = true }, natifs)
assert(next(appels) == nil, 'dégâts de chute gardés quand le réglage le demande')

appels = {}
appliquer({}, natifs)
assert(appels.multiplicateur == 0.0, 'par défaut : pas de dégâts de chute')

print('Chute : aucun dégât ni chute mortelle par défaut')
