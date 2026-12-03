-- =============================================================================
--  gf_attack - CHRONO DE MANCHE (module serveur pur, utilisé par rules.lua)
--
--  Le chrono est en pause tant qu'un attaquant est dans la zone. Sans réglage,
--  cette pause n'a pas de limite. Si Config.MaxPauseEnabled est vrai (désactivé
--  par défaut : décision de règle de jeu), elle est plafonnée à config.MaxPauseMs
--  par manche (0 : sans limite). Sans plafond, un seul joueur caché dans la zone
--  bloque le match. Ce module contient aussi le contour de zone (dansContour),
--  même calcul que le client.
-- =============================================================================

AttackChrono = {}

-- Aucun chrono en cours.
function AttackChrono.arreter(etat)
    etat.echeance = 0              -- millisecondes, 0 si aucune
    etat.chronoEnPause = false
    etat.chronoMisAJourA = 0       -- dernier tic pendant 'live'
    etat.pauseCumuleeMs = 0        -- pause déjà accordée dans la manche
end

-- Début du combat : chrono plein, plafond de pause neuf.
function AttackChrono.demarrer(etat, maintenantMs)
    AttackChrono.arreter(etat)
    etat.echeance = maintenantMs + etat.config.RoundTimeMs
    etat.chronoMisAJourA = maintenantMs
end

-- Un tic de combat. Rend true quand le temps est écoulé.
function AttackChrono.avancer(etat, maintenantMs, attaquantDansZone)
    local plafond = etat.config.MaxPauseMs or 0
    etat.chronoEnPause = attaquantDansZone and true or false
    if etat.chronoEnPause then
        local pause = maintenantMs - etat.chronoMisAJourA
        if plafond > 0 then
            pause = math.min(pause, plafond - etat.pauseCumuleeMs)
            etat.chronoEnPause = etat.pauseCumuleeMs + pause < plafond
        end
        etat.pauseCumuleeMs = etat.pauseCumuleeMs + pause
        etat.echeance = etat.echeance + pause
    end
    etat.chronoMisAJourA = maintenantMs
    return maintenantMs >= etat.echeance
end

-- Vrai si (x, y) est dans le contour : même calcul que le client.
function AttackChrono.dansContour(points, x, y)
    local dedans, j = false, #points
    for i = 1, #points do
        local a, b = points[i], points[j]
        if (a.y > y) ~= (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x then
            dedans = not dedans
        end
        j = i
    end
    return dedans
end
