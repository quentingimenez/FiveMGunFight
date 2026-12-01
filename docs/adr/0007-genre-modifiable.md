# ADR 0007 — Genre modifiable en édition du personnage

- **Statut** : accepté
- **Date** : 2026-11-30
- **Décideurs** : WardenPro

## Contexte

Le genre d'un personnage était figé après sa création : les boutons HOMME /
FEMME du créateur étaient désactivés en édition (onglet Personnage, MODIFIER
MON PERSONNAGE). Changer de corps obligeait à faire réinitialiser le
personnage par un admin, puis à tout recréer, nom compris.

## Décision

Le genre se change en édition. Le créateur repart alors des valeurs par défaut
du nouveau corps (visage, cheveux, tenue, accessoires), sans tatouages, comme à
la création. Le serveur accepte le genre dans `gf_lobby:updateAppearance`
(`male` ou `female`, sinon inchangé) et normalise l'apparence pour ce corps.
Le nom et la seed restent figés.

## Conséquences

- Un joueur peut changer de corps sans perdre son nom ni demander un admin.
- Changer de genre fait perdre l'apparence en cours : le joueur la refait.
- La règle tient dans `GFLobbyAppearanceSchema.genreEdite` (testée par
  `tests/lua/lobby_genre_test.lua`).
