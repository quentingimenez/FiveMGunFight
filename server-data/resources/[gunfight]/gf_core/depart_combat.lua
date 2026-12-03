-- =============================================================================
--  gf_core - DÉPART EN COMBAT (module serveur pur, SEC-21, ADR 0019)
--  Quitter un combat (commandes lobby, redzone, attack, changement de mode voulu
--  par le joueur) reste possible, mais compte comme une mort : le dernier tireur
--  gagne le kill. Un changement décidé par le jeu (fin de manche, admin, retour
--  au lobby, expulsion) ne compte rien.
--  Aucune native FiveM ici : server.lua fournit l'état et les accès au monde.
-- =============================================================================

DepartCombat = {}

-- Raison passée à core:SetMode par les départs voulus par le joueur.
DepartCombat.VOLONTAIRE = 'volontaire'

--- Un changement de mode est examiné comme un départ de combat si :
---   * la raison est VOLONTAIRE (sans raison, le jeu a décidé) ;
---   * la règle est active (Config.CombatLeaveIsDeath) ;
---   * le joueur est dans un mode de combat (ni lobby, ni sans mode) ;
---   * il n'est ni protégé (spectateur compris), ni déjà compté mort dans cette vie.
--- Reste à trouver un tireur à créditer (server.lua) : sans lui, rien ne change.
function DepartCombat.examiner(raison, joueur)
    return raison == DepartCombat.VOLONTAIRE and joueur.actif == true
        and joueur.mode ~= nil and joueur.mode ~= 'lobby'
        and not joueur.protege and not joueur.mort
end
