# Interface NUI — charte graphique et composants

Les pages NUI du serveur (lobby, menu pause, casier, panneau admin, HUD)
doivent se ressembler. Ce dossier fixe **une** direction visuelle, tirée des
maquettes fournies, et dit comment l'appliquer page par page.

Ce dossier ne décrit pas le fonctionnement des pages : le protocole reste dans
[`lobby.md`](../lobby.md), [`menu-pause.md`](../menu-pause.md) et
[`panneau-admin.md`](../panneau-admin.md). Il ne décrit pas non plus les
mécaniques de jeu.

## Le constat

Aujourd'hui chaque page s'habille seule :

| Ressource | Accent | Fond de panneau | Rayon |
|---|---|---|---|
| `gf_lobby` | rouge `#ff4d57` | `rgba(14, 18, 25, 0.88)` | 14 px |
| `gf_menu` | violet `#b58cff` | `rgba(20, 14, 34, 0.82)` | 8 à 18 px |
| `gf_admin` | violet `#b58cff` | `rgba(20, 14, 34, 0.82)` | 8 à 18 px |
| `gf_ui` | bleu `#4ea8ff` / rouge `#ff5a5f` | `rgba(12, 14, 20, 0.78)` | 8 px |
| `gf_maps` | rouge `#ff4d4f` | — | — |
| `gf_vehicles` | violet `#a855f7` | — | — |
| `gf_screen` | violet `#b58cff` | — | — |

Trois accents différents, des arrondis partout, aucune police embarquée. Le
joueur change d'interface sans changer de jeu.

Les maquettes imposent l'inverse : un fond noir-vert, **un** accent vert, des
angles vifs, une typographie d'affiche, et des composants qui se répètent à
l'identique d'un écran à l'autre.

## Les règles non négociables

1. **Deux couleurs d'action, pas plus.** Le vert `#3dff57` signale ce qui
   avance (valider, accepter, jouer) et l'état positif. Le rouge `#ff4d5e`
   signale ce qui détruit ou refuse. Aucun des deux ne décore.
2. **Angles vifs.** Aucun `border-radius`, sauf indication écrite au
   [§ Formes](charte-graphique.md#formes-et-ornements). Les arrondis de 8 à
   18 px actuels disparaissent.
3. **Le relief vient du fond, pas d'une ombre.** Trois surfaces seulement
   (`#040705`, `#080d0a`, `#0b110d`), un filet de 1 px, et un halo vert
   réservé au contrôle actif.
4. **Les boutons d'action sont des parallélogrammes.** Arête supérieure
   décalée de 20 % de la hauteur vers la droite. Les boutons de commande
   ordinaire restent rectangulaires.
5. **Trois familles typographiques, un rôle chacune** : affiche condensée
   oblique pour les titres, monospace espacée pour les étiquettes et les
   chiffres, sans condensée droite pour le texte courant.
6. **Les polices sont embarquées dans la ressource.** Aucun lien vers un
   service de polices : la règle [N3](../regles-de-code.md) interdit le CDN, et
   une page NUI doit s'afficher sans accès extérieur.
7. **Tout se mesure sur 1920 × 1080**, en pixels, sur une base de 4 px : les
   tailles des pages suivent le [§ Espacement](charte-graphique.md#espacement)
   et non l'inspiration du moment.
8. **Les textes restent en français** et les étiquettes en capitales. Pas
   d'émoji : les glyphes (`◆`, `✓`, `✕`, `→`) sont des caractères de texte.
9. **Une animation ne dépasse pas 240 ms.** Les barres se vident, les segments
   s'allument, rien ne rebondit.
10. **Le clavier reste utilisable** : un élément actif a toujours un liseré
    d'accent visible et un `:focus-visible` de 2 px.

## Ordre de lecture

| Document | Contenu |
|---|---|
| [`charte-graphique.md`](charte-graphique.md) | les jetons : couleurs, typographie, espacement, grille, formes, effets, mouvement |
| [`composants.md`](composants.md) | chaque composant (bouton, carte, onglet, barre, badge, champ, liste, modale, ligne de réglage, interrupteur, curseur) avec ses tailles et ses états |
| [`ecrans.md`](ecrans.md) | les sept maquettes écran par écran : anatomie, états, ce qui existe déjà, l'écart à combler |
| [`mise-en-oeuvre.md`](mise-en-oeuvre.md) | comment appliquer la charte : polices, bloc de jetons, ordre de migration, preuve attendue |

## Appliquer la charte à une page

1. **Situer** la page : quelle ressource, quels composants elle utilise déjà
   (voir l'inventaire dans [`ecrans.md`](ecrans.md)).
2. **Copier le bloc de jetons** du [§ Mise en œuvre](mise-en-oeuvre.md#2-le-bloc-de-jetons-canonique)
   dans le CSS de la page, sans le modifier.
3. **Reprendre les composants** de [`composants.md`](composants.md) au lieu
   d'en inventer : si un composant manque, il s'ajoute au document avant
   d'être écrit dans la page.
4. **Comparer** le rendu à la maquette avec `python scripts/verifier_nui.py`
   ou une capture, et consigner la preuve dans la PR.
5. **Ne rien casser** : le protocole NUI, les identifiants du DOM utilisés par
   `js/`, et les tests existants restent identiques. Une PR de charte ne change
   ni les données, ni les droits, ni les événements.

## Ce que la charte ne couvre pas

- **Les écrans sans maquette** : accueil, création de personnage, vote de
  carte, résultats de partie, killcam (lecteur et liste admin), HUD en jeu. Ils se réalignent sur les
  jetons, mais leur composition reste à concevoir (voir
  [`ecrans.md`](ecrans.md#écrans-sans-maquette)).
- **Les images de jeu** (photos d'armes, de véhicules) : elles gardent leur
  cadrage propre ; la charte ne fixe que le cadre qui les reçoit.
- **Le rendu natif de GTA** (polices des notifications natives, marqueurs) :
  hors de portée de la NUI.

## Décision

L'adoption de cette charte remplace les habillages par ressource : voir
[ADR 0005](../adr/0005-charte-graphique-nui.md).
