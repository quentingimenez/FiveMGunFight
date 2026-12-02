# ADR 0010 — HUD de combat : kevlar en bleu, bandeau de score, logo du trèfle

- **Statut** : accepté le 2026-12-02
- **Date** : 2026-12-02
- **Décideurs** : l'utilisateur (demande du 2 décembre 2026)

## Contexte

La charte ([ADR 0005](0005-charte-graphique-nui.md)) n'autorise qu'un accent
vert, le rouge du danger et l'ambre de l'administration ; le reste est une
couleur de donnée. Le HUD de combat (`gf_ui`) peignait donc le kevlar en gris
clair, à côté de la vie verte : les deux jauges se confondaient d'un coup d'œil.

L'utilisateur a demandé, pour la refonte du HUD :

- le kevlar **en bleu**, la vie **en vert** ;
- un bandeau de score en haut, « propre et dans le thème », pour l'Attaque de
  zone comme pour la Redzone ;
- un kill feed qui se lit « TUEUR [pistolet] VICTIME » ;
- les gains de trèfles en carte sur le côté, avec un logo de trèfle et la
  quantité reçue, puis **ce logo partout** à la place de l'emoji 🍀.

## Options

1. **Statu quo** : kevlar gris, emoji 🍀. Aucun écart de charte, mais deux
   jauges peu distinctes et un emoji rendu différemment selon le poste.
2. **Bleu de jauge et logo dessiné** : le bleu `#4ea8ff` (déjà la couleur de
   l'équipe bleue) devient la couleur de la jauge de kevlar, au même titre
   qu'une couleur de donnée ; un SVG unique remplace l'emoji.
3. **Bleu comme second accent** : plus simple à écrire, mais deux accents se
   disputeraient l'écran, ce que la charte refuse (règle « un seul accent »).

## Décision

L'option 2 est retenue.

- `--gf-armour: #4ea8ff` est une **couleur de jauge** : jauge de kevlar et sa
  pastille d'icône uniquement. La vie garde l'accent vert (rouge sous 25).
- Le bandeau du haut peint le bloc de score de chaque côté avec la couleur
  envoyée par le mode (`left.color`, `right.color`) ; le nombre de joueurs en
  vie reste un texte (`sub`). La Redzone envoie les kills en vert et les morts
  en gris.
- Le kill feed montre un pictogramme de pistolet (SVG, pointé vers la
  victime) ; sans tueur, une tête de mort.
- Le logo du trèfle (SVG, quatre feuilles dans une pastille carrée) est décrit
  dans la [charte](../front-end/charte-graphique.md#trèfle) ; il remplace
  l'emoji dans `gf_ui` et `gf_lobby`. `gf_core:Notify(src, texte, opts)`
  accepte `opts.clovers` (montant entier), `opts.mult` et `opts.reason` :
  `gf_ui` affiche alors la carte « +N trèfles » au lieu d'une notification
  texte.
- Notifications et cartes de trèfles forment une pile compacte à gauche, pour
  ne pas gêner la visée.

## Conséquences

- La charte gagne une section « Couleurs de jauge et de côté » et une section
  « Trèfle ».
- Le texte de la notification reste envoyé (`texte`) : un client qui ne
  connaît pas `clovers` affiche toujours une notification lisible.
- Aucune autre couleur de jauge n'est ouverte par cet ADR : une nouvelle jauge
  (endurance, munitions…) demandera sa propre décision.

## Références

- [`docs/front-end/charte-graphique.md`](../front-end/charte-graphique.md)
- `server-data/resources/[gunfight]/gf_ui/html/` (HUD), `gf_lobby/html/js/trefle.js`
