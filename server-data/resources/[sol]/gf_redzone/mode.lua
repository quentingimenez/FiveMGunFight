-- Enregistrement du mode auprès de gf_core : équipement fixe et règle de
-- dégâts. La règle reste dans server.lua (export AllowDamage), gf_core ne
-- connaît que le contrat du mode.
local function enregistrer()
    exports.gf_core:RegisterMode('redzone', {
        label = 'Redzone',
        bucket = 2,
        maxPlayers = Config.MaxPlayers,
        loadout = Config.Loadout,
        allowDamageExport = 'AllowDamage',
    })
end

enregistrer()

-- Si gf_core redémarre, son registre est neuf : on réenregistre le mode.
AddEventHandler('onResourceStart', function(res)
    if res == 'gf_core' then enregistrer() end
end)
