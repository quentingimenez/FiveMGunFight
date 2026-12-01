-- =============================================================================
--  Test de gf_core/vehicule_mode.lua : voiture donnée par un mode (redzone,
--  attaque). La voiture équipée par le joueur (casier, état gf_vehicle) passe
--  avant le véhicule de base, puis le modèle du mode ; un modèle inconnu ou qui
--  a fait planter ce jeu est sauté.
--  Lancement : lua5.4 tests/lua/vehicule_mode_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local env = setmetatable({}, { __index = _G })
assert(loadfile(root .. '/server-data/resources/[gunfight]/gf_core/vehicule_mode.lua', 't', env))()
local choisir = assert(env.GFVehiculeMode and env.GFVehiculeMode.choisir, 'GFVehiculeMode.choisir absent')

local versions = { gbbisonhf = '10', senna = '20', plante = '30' }
local function mauvais(modele) return modele == 'plante' end

assert(choisir('mode', 'senna', 'gbbisonhf', versions, mauvais) == 'senna', 'voiture équipée en premier')
assert(choisir('mode', nil, 'gbbisonhf', versions, mauvais) == 'gbbisonhf', 'sans voiture équipée : véhicule de base')
assert(choisir('mode', 'inconnue', 'gbbisonhf', versions, mauvais) == 'gbbisonhf', 'voiture non déclarée ignorée')
assert(choisir('mode', 'plante', 'gbbisonhf', versions, mauvais) == 'gbbisonhf', 'voiture qui a fait planter ce jeu ignorée')
assert(choisir('mode', 42, 'gbbisonhf', versions, mauvais) == 'gbbisonhf', 'valeur non textuelle ignorée')
assert(choisir('mode', nil, 'plante', versions, mauvais) == 'mode', 'base inutilisable : modèle du mode')
assert(choisir('mode', 'senna', 'gbbisonhf', nil, mauvais) == 'mode', 'gf_vehicles absent : modèle du mode')

print('Voiture des modes : équipée, puis base, puis modèle du mode')
