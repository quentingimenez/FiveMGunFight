# ADR 0005 — Charte graphique des interfaces NUI

- **Statut** : accepté le 2026-11-29
- **Date** : 2026-11-29
- **Décideurs** : WardenPro

## Contexte

Sept maquettes ont été fournies comme référence d'interface : lobby principal,
recherche de partie, validation de partie, menu pause, casier, armes
d'administration et administration des joueurs. Le serveur ne leur ressemble
pas.

Le relevé est mesurable : sept ressources NUI, six blocs de jetons différents,
trois accents concurrents (rouge `#ff4d57` dans le lobby, violet `#b58cff` dans
le menu, l'admin et l'écran de sélection, bleu `#4ea8ff` dans le HUD), des
rayons de 8 à 18 px partout, un `backdrop-filter` sur les panneaux du menu, et
aucune police embarquée — toutes les pages retombent sur `Segoe UI`. Les
maquettes, elles, montrent un seul accent vert, des angles vifs et une
typographie d'affiche.

Le joueur change d'interface sans changer de jeu. Le coût augmente à chaque
écran ajouté : un huitième habillage serait né avec la validation de partie.

## Options

1. **Statu quo** : chaque ressource garde son habillage. Coût nul, mais
   l'hétérogénéité s'aggrave et les maquettes restent sans effet.
2. **Réalignement intégral en une PR** : cohérence immédiate, mais une PR qui
   touche cinq ressources et huit feuilles de style ne se relit pas, ne se
   vérifie pas écran par écran, et ne se revert que globalement.
3. **Les maquettes comme référence, migration page par page** : chaque PR
   touche une ressource, se capture avant/après et se vérifie seule. Prix : le
   bloc de jetons est dupliqué à l'identique dans chaque page.
4. **Paquet CSS partagé dans une ressource commune** : une seule source de
   jetons, mais une ressource supplémentaire, un chargement de calque NUI
   supplémentaire et une dépendance nouvelle entre `ui_page` ; hors du
   périmètre d'une mise à l'identité visuelle.

## Décision

L'option 3 est retenue : **les maquettes deviennent la référence unique des
interfaces**, documentée dans [`docs/front-end/`](../front-end/README.md), et la
mise en conformité se fait ressource par ressource.

Règles d'application :

- **Un accent d'action**, le vert `#3dff57` ; le rouge `#ff4d5e` pour le refus
  et la destruction ; l'ambre `#f5c84b` réservé aux écrans d'administration.
- **Aucun arrondi**, aucune ombre floue, aucun `backdrop-filter`.
- **Polices embarquées** sous licence OFL dans chaque ressource
  (`html/fonts/`), déclarées dans `files {}` du `fxmanifest.lua` : Saira
  Condensed pour l'affiche et le texte, JetBrains Mono pour les étiquettes.
- **Jetons dupliqués** en tête du CSS principal de chaque page, avec renvoi au
  document de référence ; ils ne se modifient que dans le document.
- **Ordre de migration** : `gf_admin`, `gf_menu`, `gf_lobby`, `gf_ui`, puis
  `gf_maps`, `gf_vehicles` et `gf_screen`.
- **Périmètre fermé** : une PR de réalignement ne change ni les identifiants du
  DOM, ni le protocole NUI, ni les données, ni les droits.

## Conséquences

- `docs/front-end/` devient la référence : toute page NUI s'y conforme, et tout
  composant nouveau s'y documente avant d'être codé.
- Cinq PR de migration restent à ouvrir, une par ressource, chacune avec ses
  captures avant/après et la sortie de `scripts/verifier_nui.py`.
- Les habillages actuels sont abandonnés : rouge du lobby, violet du menu, de
  l'administration et de l'écran de sélection, bleu du HUD.
- La duplication du bloc de jetons est assumée. Si elle devient pénible, un
  ADR ultérieur pourra la remplacer par une ressource partagée ; il ne se
  décidera pas au détour d'une PR de style.
- L'écran de validation de partie (maquette A) n'est pas couvert : il n'existe
  pas côté serveur, et sa règle (délai, exclusion d'un absent, retour en file)
  est une décision produit qui demande son propre ADR.
- L'identité exacte de la police des maquettes reste inconnue (PNG sans
  métadonnées) ; la substitution est documentée et remplaçable sans toucher au
  reste de la charte.

## Références

- [`docs/front-end/README.md`](../front-end/README.md), [`charte-graphique.md`](../front-end/charte-graphique.md),
  [`composants.md`](../front-end/composants.md), [`ecrans.md`](../front-end/ecrans.md),
  [`mise-en-oeuvre.md`](../front-end/mise-en-oeuvre.md)
- Maquettes transmises le 29 novembre 2026 (sept écrans, 1036 à 1528 px de large)
- Règle N3 « sans CDN » : [`docs/regles-de-code.md`](../regles-de-code.md)
