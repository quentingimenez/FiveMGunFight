-- =============================================================================
--  gf_menu - CROSSHAIR : règles pures (sans natif FiveM)
--  La page (html/js/crosshair_geo.js) calcule les formes du crosshair ; le
--  client (crosshair.lua) les revalide ici avant de les garder et de les
--  dessiner, et range les profils enregistrés par le joueur.
--  Testé par tests/lua/crosshair_regles_test.lua.
-- =============================================================================

GFCrosshairRegles = {}

GFCrosshairRegles.MAX_RECTS = 18     -- même limite que crosshair_geo.js
GFCrosshairRegles.MAX_COORD = 64     -- px 1080p : écart + longueur maximum, avec marge
GFCrosshairRegles.MAX_TAILLE = 48    -- px 1080p : longueur + contour, avec marge
GFCrosshairRegles.MAX_PROFILS = 12
GFCrosshairRegles.MAX_NOM = 20
GFCrosshairRegles.REFERENCE = 1080   -- hauteur d'écran des pixels de réglage

local function borne(valeur, min, max)
    valeur = tonumber(valeur)
    if not valeur or valeur ~= valeur then return nil end
    if valeur < min then return min end
    if valeur > max then return max end
    return valeur
end

local function arrondi(valeur)
    return math.floor(valeur + 0.5)
end

--- Formes reçues de la page : liste de { x, y, w, h, r, g, b, a }. Une forme
--- incomplète est ignorée ; les valeurs sont bornées. nil si ce n'est pas une liste.
function GFCrosshairRegles.validerRects(liste)
    if type(liste) ~= 'table' then return nil end
    local R = GFCrosshairRegles
    local sortie = {}
    for _, f in ipairs(liste) do
        if #sortie >= R.MAX_RECTS then break end
        if type(f) == 'table' then
            local forme = {
                x = borne(f.x, -R.MAX_COORD, R.MAX_COORD),
                y = borne(f.y, -R.MAX_COORD, R.MAX_COORD),
                w = borne(f.w, 0, R.MAX_TAILLE),
                h = borne(f.h, 0, R.MAX_TAILLE),
                r = borne(f.r, 0, 255), g = borne(f.g, 0, 255),
                b = borne(f.b, 0, 255), a = borne(f.a, 0, 255),
            }
            if forme.x and forme.y and forme.w and forme.h and forme.r and forme.g and forme.b and forme.a then
                for _, cle in ipairs({ 'r', 'g', 'b', 'a' }) do forme[cle] = arrondi(forme[cle]) end
                sortie[#sortie + 1] = forme
            end
        end
    end
    return sortie
end

--- Nom de profil : espaces resserrés, MAX_NOM caractères au plus, nil si vide.
function GFCrosshairRegles.nettoyerNom(nom)
    if type(nom) ~= 'string' then return nil end
    nom = nom:gsub('%c', ''):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
    if nom == '' then return nil end
    return nom:sub(1, GFCrosshairRegles.MAX_NOM)
end

local function memeNom(a, b)
    return a:lower() == b:lower()
end

--- Ajoute ou remplace (même nom, sans tenir compte de la casse) un profil.
--- Au-delà de MAX_PROFILS, le plus ancien est retiré. nil si l'entrée est invalide.
function GFCrosshairRegles.ajouterProfil(profils, nom, reglages)
    nom = GFCrosshairRegles.nettoyerNom(nom)
    if not nom or type(reglages) ~= 'table' then return nil end
    local sortie = {}
    local remplace = false
    for _, p in ipairs(type(profils) == 'table' and profils or {}) do
        if type(p) == 'table' and type(p.nom) == 'string' then
            if memeNom(p.nom, nom) then
                sortie[#sortie + 1] = { nom = nom, reglages = reglages }
                remplace = true
            else
                sortie[#sortie + 1] = p
            end
        end
    end
    if not remplace then sortie[#sortie + 1] = { nom = nom, reglages = reglages } end
    while #sortie > GFCrosshairRegles.MAX_PROFILS do table.remove(sortie, 1) end
    return sortie
end

function GFCrosshairRegles.supprimerProfil(profils, nom)
    local sortie = {}
    for _, p in ipairs(type(profils) == 'table' and profils or {}) do
        if type(p) == 'table' and type(p.nom) == 'string'
            and not (type(nom) == 'string' and memeNom(p.nom, nom)) then
            sortie[#sortie + 1] = p
        end
    end
    return sortie
end

--- Forme en pixels 1080p -> arguments de DrawRect (centre et taille relatifs à
--- l'écran). Les tailles sont arrondies au pixel, jamais sous un pixel.
function GFCrosshairRegles.versEcran(forme, largeur, hauteur)
    local echelle = hauteur / GFCrosshairRegles.REFERENCE
    local w = math.max(1, arrondi(forme.w * echelle))
    local h = math.max(1, arrondi(forme.h * echelle))
    local x = largeur / 2 + arrondi(forme.x * echelle)
    local y = hauteur / 2 + arrondi(forme.y * echelle)
    return x / largeur, y / hauteur, w / largeur, h / hauteur
end
