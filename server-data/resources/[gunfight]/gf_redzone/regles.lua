-- =============================================================================
--  gf_redzone - RÈGLES PARTAGÉES (serveur et client, sans natif FiveM)
--  Le serveur décide des dégâts (server.lua, allowDamage) ; le client applique
--  la même règle AVANT le tir, pour ne jamais afficher une mort que le serveur
--  refusera (sinon le tireur voit un corps alors que la victime vit).
--  Testé par tests/lua/redzone_regles_test.lua.
-- =============================================================================

GFRedzoneRegles = {}

-- Marge (m) au bord de la zone. Un joueur dehors ne peut pas tirer (le tir est
-- coupé dès la ligne franchie, client.lua) : il ne doit pas non plus pouvoir
-- être tué depuis la zone. Le client bloque donc dès la ligne ; le serveur ne
-- tolère qu'un mètre, l'écart de position dû à la latence (le client reste plus
-- strict : mieux vaut un tir bloqué au ras du bord qu'une fausse mort).
GFRedzoneRegles.MARGE_SERVEUR = 1.0
GFRedzoneRegles.MARGE_CLIENT = 0.0

--- Dégâts autorisés entre deux joueurs. distTireur / distVictime : distance
--- au bord de la zone (négative dedans). tireurEnVehicule : tir depuis un
--- véhicule interdit. marge : MARGE_SERVEUR ou MARGE_CLIENT.
function GFRedzoneRegles.degatsAutorises(distTireur, distVictime, tireurEnVehicule, marge)
    if tireurEnVehicule then return false end
    marge = tonumber(marge) or GFRedzoneRegles.MARGE_SERVEUR
    distTireur, distVictime = tonumber(distTireur), tonumber(distVictime)
    if not distTireur or not distVictime then return false end
    return distTireur <= marge and distVictime <= marge
end
