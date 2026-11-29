-- =============================================================================
--  Tests de gf_inventory/coloris.lua : débloquer une arme donne tous ses coloris.
--  Lancement : lua5.4 tests/lua/inventory_coloris_test.lua
-- =============================================================================

local root = os.getenv('GF_ROOT') or '.'
dofile(root .. '/server-data/resources/[gunfight]/gf_inventory/coloris.lua')

local reussis, echecs = 0, 0
local function verifier(nom, fonction)
    local ok, erreur = pcall(fonction)
    if ok then reussis = reussis + 1 else echecs = echecs + 1 print(('ECHEC  %s : %s'):format(nom, tostring(erreur))) end
end

local catalogue = {
    { id = 'augblue', name = 'WEAPON_AUGVVSBLUE' },
    { id = 'auggold', name = 'WEAPON_AUGVVSGOLD' },
    { id = 'augpink', name = 'WEAPON_AUGVVSPINK' },
    { id = 'g18red', name = 'WEAPON_G18RED' },
    { id = 'g18blue', name = 'WEAPON_G18BLUE' },
    { id = 'special', name = 'WEAPON_SPECIALCARBINE' },
}
local familles = {
    WEAPON_AUGVVSBLUE = 'AUGVVS', WEAPON_AUGVVSGOLD = 'AUGVVS', WEAPON_AUGVVSPINK = 'AUGVVS',
    WEAPON_G18RED = 'G18', WEAPON_G18BLUE = 'G18',
}

local function decoder(texte)
    -- Décodeur minimal pour le test : { "NOM": { "famille": "F" }, ... }
    local resultat = {}
    for nom, famille in texte:gmatch('"([%w_]+)"%s*:%s*{%s*"famille"%s*:%s*"([%w_]+)"') do
        resultat[nom] = { famille = famille }
    end
    return resultat
end

verifier('familles : lues depuis le JSON, vide si illisible', function()
    local f = GFInventaireColoris.familles('{"WEAPON_G18RED": {"famille": "G18"}}', decoder)
    assert(f.WEAPON_G18RED == 'G18')
    assert(next(GFInventaireColoris.familles(nil, decoder)) == nil, 'texte absent')
    assert(next(GFInventaireColoris.familles('x', function() error('json') end)) == nil, 'JSON invalide')
end)

verifier('autres : tous les coloris de la famille, sans l arme elle-même', function()
    local ids = GFInventaireColoris.autres(catalogue, familles, 'auggold')
    table.sort(ids)
    assert(#ids == 2 and ids[1] == 'augblue' and ids[2] == 'augpink', table.concat(ids, ','))
    assert(#GFInventaireColoris.autres(catalogue, familles, 'special') == 0, 'arme sans famille')
    assert(#GFInventaireColoris.autres(catalogue, familles, 'inconnue') == 0, 'arme inconnue')
end)

verifier('manquants : complète chaque famille possédée, sans doublon', function()
    local ajout = GFInventaireColoris.manquants(catalogue, familles, { augblue = true, augpink = true, g18red = true, special = true })
    assert(#ajout == 2 and ajout[1] == 'auggold' and ajout[2] == 'g18blue', table.concat(ajout, ','))
    assert(#GFInventaireColoris.manquants(catalogue, familles, { special = true }) == 0, 'rien à ajouter')
end)

verifier('memeFamille : deux coloris d une même arme, pas la même arme ni une autre', function()
    assert(GFInventaireColoris.memeFamille(catalogue, familles, 'augblue', 'auggold'))
    assert(not GFInventaireColoris.memeFamille(catalogue, familles, 'augblue', 'augblue'), 'même arme')
    assert(not GFInventaireColoris.memeFamille(catalogue, familles, 'augblue', 'g18red'), 'autre famille')
    assert(not GFInventaireColoris.memeFamille(catalogue, familles, 'special', 'augblue'), 'sans famille')
    assert(not GFInventaireColoris.memeFamille(catalogue, familles, nil, 'augblue'), 'emplacement vide')
end)

print(('Coloris de l inventaire : %d test(s) réussi(s), %d échec(s)'):format(reussis, echecs))
if echecs > 0 then os.exit(1) end
