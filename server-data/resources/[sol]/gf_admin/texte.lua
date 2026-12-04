-- =============================================================================
--  gf_admin - TEXTE (module pur, aucune native FiveM)
--  Troncature par caractères UTF-8 (les colonnes VARCHAR de la base comptent des
--  caractères) et nettoyage des textes libres. Chargé par fxmanifest dans gf_admin,
--  et par dofile dans tests/lua/.
-- =============================================================================

TexteAdmin = {}

--- Tronque à `max` caractères, sans couper un caractère UTF-8. Une séquence
--- invalide ne garde que l'ASCII.
function TexteAdmin.tronquer(texte, max)
    if type(texte) ~= 'string' then return '' end
    local longueur = utf8.len(texte)
    if not longueur then
        texte = texte:gsub('[\128-\255]', '')
        longueur = #texte
    end
    if longueur <= max then return texte end
    return texte:sub(1, utf8.offset(texte, max + 1) - 1)
end

--- Texte libre : contrôles et séparateurs retirés, espaces réduits, borné.
function TexteAdmin.nettoyer(texte, max)
    if type(texte) ~= 'string' then return '' end
    local propre = texte:gsub('%c', ' '):gsub('[;|\\`"]', '')
    propre = propre:gsub('%s+', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    return (TexteAdmin.tronquer(propre, max):gsub('%s+$', ''))
end
