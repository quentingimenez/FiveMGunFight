-- =============================================================================
--  Test de gf_thumbs/index.lua : liste des photos livrées avec la ressource.
--  Le serveur la publie au démarrage (GlobalState.gf_thumbs_fichiers) : le jeu
--  donne l'adresse cfx-nui d'une photo sans relire son fichier PNG (jusqu'à
--  40 Mo lus à la première ouverture d'un menu, avant).
--  Lancement : lua5.4 tests/lua/thumbs_index_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
local env = setmetatable({}, { __index = _G })
assert(loadfile(root .. '/server-data/resources/[gunfight]/gf_thumbs/index.lua', 't', env))()
local I = assert(env.ThumbsIndex, 'ThumbsIndex absent')

-- Sortie de « ls -1 » : seuls les noms de photo valides sont gardés.
local index = I.depuisListe({ 'senna.png', 'WEAPON_PISTOL.png', '../evade.png', 'notes.txt', 'a b.png', '' })
assert(index.senna == true and index.WEAPON_PISTOL == true, 'photos gardées')
assert(index['../evade'] == nil and index['a b'] == nil and index.notes == nil, 'noms invalides ignorés')

local publie = { vehicles = { senna = true } }
assert(I.livree(publie, 'vehicles', 'senna') == true, 'photo livrée : adresse directe')
assert(I.livree(publie, 'vehicles', 'rs6') == false, 'photo absente au démarrage : demandée au serveur')
assert(I.livree(nil, 'vehicles', 'senna') == nil, 'pas de liste publiée : ancienne vérification')
assert(I.livree(publie, 'weapons', 'x') == nil, 'famille non listée : ancienne vérification')

print('Photos livrées : liste lue sans relire les fichiers')
