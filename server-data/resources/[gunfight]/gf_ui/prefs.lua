-- =============================================================================
--  gf_ui - PRÉFÉRENCES D'AFFICHAGE (module pur, sans native ni I/O)
--  Ce que le joueur choisit de voir en combat, réglé dans les Paramètres du
--  lobby. client.lua les garde sur le poste (KVP) et les expose par les exports
--  GetPrefs / SetPref ; ce module ne fait que valider.
--  Une préférence vaut true (affiché) tant que le joueur ne l'a pas coupée :
--  une donnée absente ou illisible n'enlève jamais rien de l'écran.
-- =============================================================================

GFPrefs = {}

-- Clés connues, dans l'ordre où les Paramètres les affichent :
--   hitmarker : croix et chiffre de dégâts au centre de l'écran ;
--   killfeed  : fil des éliminations ;
--   killcam   : vidéo de l'écran du tueur après une mort (gf_killcam).
GFPrefs.CLES = { 'hitmarker', 'killfeed', 'killcam' }

local CONNUES = {}
for _, cle in ipairs(GFPrefs.CLES) do CONNUES[cle] = true end

--- Table complète à partir d'une donnée relue (KVP) : seules les clés connues
--- passent, et seul le booléen false masque un élément.
function GFPrefs.normaliser(valeur)
    local source = type(valeur) == 'table' and valeur or {}
    local prefs = {}
    for _, cle in ipairs(GFPrefs.CLES) do
        prefs[cle] = source[cle] ~= false
    end
    return prefs
end

--- Nouvelle table avec `cle` changée, ou nil si la clé est inconnue ou si la
--- valeur n'est pas un booléen. La table reçue n'est jamais modifiée.
function GFPrefs.definir(prefs, cle, valeur)
    if type(cle) ~= 'string' or not CONNUES[cle] or type(valeur) ~= 'boolean' then return nil end
    local nouvelles = GFPrefs.normaliser(prefs)
    nouvelles[cle] = valeur
    return nouvelles
end
