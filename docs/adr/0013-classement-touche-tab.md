# ADR 0013 — Classement sur TAB

- **Statut** : accepté
- **Date** : 2026-12-03
- **Décideurs** : Warden696

## Contexte

Demande de l'utilisateur : « fait en sorte que en redzone et attaque de zone
sur tab il y ai le tab actuellement c'est sur la touche w ». Le classement de
`gf_ui` s'ouvrait en maintenant la touche « Z » de FiveM — FiveM nomme les
touches en QWERTY, donc ce « Z » est la touche physique **W** sur un clavier
AZERTY. La demande : le classement sur **TAB** à la place.

## Options

1. **Garder Z (touche physique W en AZERTY)** : rien à coder, mais défaut non
   standard, et l'utilisateur demande explicitement TAB.
2. **TAB par défaut** : standard des jeux de tir pour un classement. Sur GTA
   vanilla, TAB ouvre la roue d'armes (`INPUT_SELECT_WEAPON`) ; sur ce serveur,
   ce conflit n'existe pas : `gf_core` coupe déjà le contrôle 37 en permanence
   (`WEAPON_SWITCH_CONTROLS`, avec la molette, les touches 1 à 9 de GTA et le
   changement d'arme en véhicule) et l'arsenal passe par les touches de
   `gf_loadout` et des items.

## Décision

Défaut **TAB**, modifiable dans Paramètres > Raccourcis clavier > FiveM
(`RegisterKeyMapping('+gf_scoreboard', …, 'keyboard', 'TAB')`). Rien d'autre :
aucun contrôle GTA à couper dans `gf_ui`, la roue d'armes étant déjà
désactivée sur tout le serveur.

## Conséquences

- W/Z ne montre plus le classement.
- GTA peut rouvrir la grande carte avec Z ; `gf_ui` la referme déjà à chaque
  image (défaut de démarrage : elle restait parfois ouverte, carte géante en
  bas à gauche).
- Un joueur qui avait personnalisé son raccourci dans FiveM garde son réglage :
  changer le défaut ne touche pas les réglages déjà enregistrés.

## Références

- `server-data/resources/[gunfight]/gf_ui/client.lua`
- `server-data/resources/[gunfight]/gf_core/client.lua` (roue d'armes déjà coupée)
- `tests/lua/ui_hud_relais_test.lua`
