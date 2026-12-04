-- =============================================================================
--  gf_lobby - TOUCHES (module pur, sans native ni I/O)
--  Liste des touches du serveur montrée dans Paramètres > COMMANDES. Lecture
--  seule : une touche se change dans Échap > Paramètres > Raccourcis clavier >
--  FiveM, pas ici. hub.lua fournit le résolveur (natif du jeu) ; ce module ne
--  fait que nommer les touches. Testé par tests/lua/lobby_parametres_test.lua.
-- =============================================================================

GFTouches = {}

-- Commandes déclarées par RegisterKeyMapping dans les autres ressources, avec
-- leur touche par défaut. Le test vérifie que la liste suit gf_attack/config.lua
-- (Config.Items) et gf_core/config.lua (Config.WeaponSlots) ; le classement vient
-- de gf_ui/client.lua (+gf_scoreboard). `mode` : seulement si la touche ne sert
-- que dans un mode.
GFTouches.LISTE = {
    { commande = '+gf_slot1', libelle = 'Arme 1', defaut = '1' },
    { commande = '+gf_slot2', libelle = 'Arme 2', defaut = '2' },
    { commande = '+gf_scoreboard', libelle = 'Classement', defaut = 'TAB' },
    { commande = '+gf_bandage', libelle = 'Bandage', defaut = '3', mode = 'Attaque de zone' },
    { commande = '+gf_kevlar', libelle = 'Kevlar', defaut = '4', mode = 'Attaque de zone' },
}

-- Touches que le joueur ne peut pas changer.
GFTouches.FIXES = {
    { libelle = 'Menu pause', touche = 'ÉCHAP' },
}

-- Affiché quand le joueur a réglé une touche que ce module ne sait pas nommer :
-- montrer la touche par défaut serait faux.
GFTouches.INCONNUE = 'PERSONNALISÉE'

-- Codes « b_<n> » du jeu pour les touches sans caractère. Relevé d'usage, non
-- documenté par Cfx.re : un code absent donne « PERSONNALISÉE », une entrée
-- fausse se corrige ici. Souris : le nom du bouton, jamais un pictogramme
-- (charte, « Barre de touches »).
local SPECIALES = {
    b_100 = 'CLIC GAUCHE', b_101 = 'CLIC DROIT', b_102 = 'CLIC MOLETTE',
    b_115 = 'MOLETTE HAUT', b_116 = 'MOLETTE BAS',
    b_170 = 'F1', b_171 = 'F2', b_172 = 'F3', b_173 = 'F4', b_174 = 'F5', b_175 = 'F6',
    b_176 = 'F7', b_177 = 'F8', b_178 = 'F9', b_179 = 'F10', b_180 = 'F11', b_181 = 'F12',
    b_194 = 'FLÈCHE HAUT', b_195 = 'FLÈCHE BAS', b_196 = 'FLÈCHE GAUCHE', b_197 = 'FLÈCHE DROITE',
    b_198 = 'SUPPR', b_199 = 'ÉCHAP',
    b_1000 = 'MAJ GAUCHE', b_1002 = 'TAB', b_1003 = 'ENTRÉE', b_1004 = 'RETOUR ARRIÈRE',
    b_1012 = 'VERR MAJ', b_1013 = 'CTRL GAUCHE', b_1015 = 'ALT GAUCHE',
    b_2000 = 'ESPACE',
}

local LONGUEUR_MAX = 12

--- Nom affiché d'une touche à partir du texte brut du jeu
--- (GetControlInstructionalButton) : « t_E » -> « E », « b_1002 » -> « TAB ».
--- nil si le texte n'est pas reconnu.
function GFTouches.libelle(brut)
    if type(brut) ~= 'string' then return nil end
    if brut:sub(1, 2) == 'b_' then return SPECIALES[brut] end
    if brut:sub(1, 2) ~= 't_' then return nil end
    local texte = brut:sub(3)
    if texte == '' or #texte > LONGUEUR_MAX or texte:find('%c') then return nil end
    return texte:upper()
end

--- Liste complète pour la page : { libelle, touche, mode, fixe }.
--- `resoudre(commande)` rend le texte brut de la touche réglée par le joueur ;
--- absent, en erreur ou sans réponse, la touche par défaut est affichée.
function GFTouches.construire(resoudre)
    local liste = {}
    for _, entree in ipairs(GFTouches.LISTE) do
        local touche = entree.defaut
        if type(resoudre) == 'function' then
            local ok, brut = pcall(resoudre, entree.commande)
            if ok and type(brut) == 'string' and brut ~= '' then
                touche = GFTouches.libelle(brut) or GFTouches.INCONNUE
            end
        end
        liste[#liste + 1] = { libelle = entree.libelle, touche = touche, mode = entree.mode, fixe = false }
    end
    for _, entree in ipairs(GFTouches.FIXES) do
        liste[#liste + 1] = { libelle = entree.libelle, touche = entree.touche, fixe = true }
    end
    return liste
end
