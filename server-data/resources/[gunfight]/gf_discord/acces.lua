-- =============================================================================
--  gf_discord - RÈGLE D'ACCÈS : ÊTRE MEMBRE DU SERVEUR DISCORD (module pur)
--  Sans native FiveM : testé par tests/lua/discord_acces_test.lua.
--   - Discord non lié à FiveM : refus, avec la marche à suivre ;
--   - membre du serveur Discord (HTTP 200) : accepté ;
--   - pas membre (HTTP 404) : refus, avec le lien d'invitation ;
--   - Discord en panne ou jeton refusé : accepté (on ne ferme pas le serveur
--     à tout le monde pour une panne extérieure), panne signalée au journal ;
--   - admin : toujours accepté.
--  docs/discord.md § Accès au serveur.
-- =============================================================================

GFDiscordAcces = {}
local A = GFDiscordAcces

A.API = 'https://discord.com/api/v10'
A.MEMBRE_INCONNU = 10007   -- code d'erreur Discord « Unknown Member »

--- Code d'erreur JSON de Discord (`"code": 10007`) lu dans la réponse, ou nil.
function A.codeErreur(corps)
    if type(corps) ~= 'string' then return nil end
    local code = corps:match('"code"%s*:%s*(%d+)')
    return code and tonumber(code) or nil
end

local function snowflake(valeur)
    return type(valeur) == 'string' and valeur:match('^%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d+$') ~= nil
        and #valeur <= 20
end
A.snowflake = snowflake

--- true si le contrôle d'accès doit s'appliquer.
function A.actif(reglages)
    return reglages ~= nil and reglages.requis == true
        and type(reglages.jeton) == 'string' and reglages.jeton ~= ''
        and snowflake(reglages.guilde)
end

--- Identifiant Discord (chaîne de chiffres) tiré des identifiants FiveM, ou nil.
function A.idDiscord(identifiants)
    if type(identifiants) ~= 'table' then return nil end
    for _, id in ipairs(identifiants) do
        local valeur = type(id) == 'string' and id:match('^discord:(.+)$')
        if valeur and snowflake(valeur) then return valeur end
    end
    return nil
end

function A.urlMembre(guilde, id)
    return ('%s/guilds/%s/members/%s'):format(A.API, guilde, id)
end

local function avecInvitation(texte, invitation)
    if type(invitation) == 'string' and invitation ~= '' then
        return texte .. ' Rejoins-le ici : ' .. invitation
    end
    return texte
end

--- Décision d'accès. `entree` : { idDiscord, admin, code, invitation }.
--- Rend { accepte = bool, message = texte de refus, panne = bool }.
function A.decider(entree)
    if entree.admin then return { accepte = true } end
    if not entree.idDiscord then
        return {
            accepte = false,
            message = avecInvitation(
                'Ton compte Discord doit être lié à FiveM pour jouer : ouvre l\'application Discord'
                .. ' sur ce PC, puis relance FiveM (Paramètres FiveM > Comptes > Discord).',
                entree.invitation),
        }
    end
    if entree.code == 200 then return { accepte = true } end
    -- 404 : seul « membre inconnu » (10007) est un refus ; « serveur inconnu »
    -- (10004) ou autre veut dire mauvaise configuration, traitée comme panne.
    if entree.code == 404 and entree.erreurDiscord == A.MEMBRE_INCONNU then
        return {
            accepte = false,
            message = avecInvitation('Tu dois être membre du serveur Discord pour jouer.', entree.invitation),
        }
    end
    -- 401/403 (jeton), 429 (limite), 5xx, 0 ou -1 (pas de réponse) : panne.
    return { accepte = true, panne = true }
end

return A
