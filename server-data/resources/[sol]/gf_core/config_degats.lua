-- Fusils à pompe : BulletsInBatch > 1 dans gf_weapons/data/*/weapons.meta, Damage et
-- BulletsInBatch recopiés. Dégât rendu à la victime permise d'un tir mêlé quand
-- weaponDamage vaut 0 (Config.ShotValidation, config.lua) :
--   arrondi(damage x plombs x partPlombs), borné à degatMax.
-- Tenu à jour par tests/test_degats_melee.py.
Config.ShotValidation.degatsMeles = {
    WEAPON_bfshottyblue = { damage = 80, plombs = 8 },
    WEAPON_bfshottygreen = { damage = 80, plombs = 8 },
    WEAPON_bfshottyorange = { damage = 80, plombs = 8 },
    WEAPON_bfshottypink = { damage = 80, plombs = 8 },
    WEAPON_bfshottypurple = { damage = 80, plombs = 8 },
    WEAPON_bfshottyyellow = { damage = 80, plombs = 8 },
    WEAPON_JAK12 = { damage = 32, plombs = 8 },
    WEAPON_RMMOSSBERG500 = { damage = 40, plombs = 8 },
    WEAPON_SHOTPAJ = { damage = 30, plombs = 8 },
    WEAPON_SOS = { damage = 40, plombs = 8 },
    WEAPON_SPAS12 = { damage = 29, plombs = 8 },
    WEAPON_SUNCHASEREASTER = { damage = 32, plombs = 8 },
    WEAPON_SUNCHASER = { damage = 32, plombs = 8 },
    WEAPON_WATERPUMP = { damage = 40, plombs = 8 },
    WEAPON_WATERSHOTGUN = { damage = 40, plombs = 8 },
    WEAPON_winterdrumred = { damage = 80, plombs = 8 },
}
