# ADR 0011 — Pas de dégâts de chute

- **Statut** : accepté
- **Date** : 2026-12-02
- **Décideurs** : Warden696

## Contexte

Demande de l'utilisateur : « désactive les dégâts de chute ». En redzone et en
attaque, une chute (toit, talus, sortie de voiture en marche) retire de la vie
ou tue sans combat, ce qui ne sert pas le jeu.

## Décision

- `Config.FallDamage = false` (défaut) dans `gf_core/config.lua` : aucun dégât
  de chute, dans tous les modes.
- `gf_core/chute.lua` met à 0 les multiplicateurs de dégâts de chute
  (`SetFallDamageMultiplier`, `SetFallDamageLandOnFootMultiplier`) et rend la
  hauteur de chute mortelle hors d'atteinte (`SetPlayerKillFallHeight`). Le
  client l'applique au démarrage et à chaque apparition.
- `Config.FallDamage = true` rend le comportement normal de GTA.

## Conséquences

- Les autres dégâts (balles, explosions, écrasement par un véhicule) ne
  changent pas.
- Réglage côté client, comme le reste des dégâts subis : un client modifié
  pouvait déjà ignorer les chutes.
