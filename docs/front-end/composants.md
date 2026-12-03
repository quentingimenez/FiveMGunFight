# Composants

Chaque composant des maquettes, avec son anatomie, ses tailles, ses états et
l'extrait CSS qui va bien. Les valeurs viennent de la
[charte](charte-graphique.md) : les tailles en pixels supposent la référence
1920 × 1080, les couleurs renvoient aux jetons.

Convention de nommage : un composant partagé porte le préfixe `gf-`
(`.gf-btn`, `.gf-card`). Les classes existantes des pages (`.panel`, `.btn`,
`.mode-card`, `.rail-item`…) **gardent leur nom**, faute de quoi le JavaScript
qui les cible casse ; elles adoptent seulement les jetons et les valeurs de ce
document.

## Bouton d'action

Bouton principal, en parallélogramme.

| Propriété | Compact | Standard | Carte | CTA d'écran |
|---|---|---|---|---|
| Hauteur | 36 | 48 | 64 | 112 |
| Rembourrage horizontal | 28 | 36 | 44 | 56 |
| Taille du libellé | 13 | 16 | 18 | 24 |
| Décalage du parallélogramme | 7 | 10 | 13 | 22 |

Le rembourrage gauche vaut le rembourrage horizontal + le décalage, pour que le
texte paraisse centré malgré l'oblique.

```css
.gf-btn {
  --btn-h: var(--gf-control-m);
  --btn-pad: 36px;
  --btn-fs: 16px;
  --skew: calc(var(--btn-h) * 0.2);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  height: var(--btn-h);
  padding: 0 calc(var(--btn-pad) + var(--skew)) 0 var(--btn-pad);
  border: 0;
  border-radius: 0;
  font-family: var(--gf-font-display);
  font-weight: 800;
  font-style: italic;
  font-size: var(--btn-fs);
  letter-spacing: 0.02em;
  text-transform: uppercase;
  cursor: pointer;
  transition: background var(--gf-fast) var(--gf-ease), color var(--gf-fast) var(--gf-ease);
}

/* une seule classe de taille par bouton */
.gf-btn--compact { --btn-h: var(--gf-control-s); --btn-pad: 28px; --btn-fs: 13px; }
.gf-btn--card    { --btn-h: var(--gf-control-l); --btn-pad: 44px; --btn-fs: 18px; }
.gf-btn--hero    { --btn-h: var(--gf-control-xl); --btn-pad: 56px; --btn-fs: 24px; }

.gf-btn--primary {
  clip-path: polygon(0.2em 0, 100% 0, calc(100% - 0.2em) 100%, 0 100%);
  background: var(--gf-accent);
  color: var(--gf-text-ink);
}

.gf-btn--primary:hover { background: var(--gf-accent-hover); }
.gf-btn--primary:focus-visible { outline: 2px solid var(--gf-accent); outline-offset: 3px; }

.gf-btn--danger {
  border: 1px solid var(--gf-danger-line);
  background: var(--gf-danger-weak);
  color: var(--gf-danger-text);
}

.gf-btn--ghost {
  background: transparent;
  color: var(--gf-text-2);
  font-family: var(--gf-font-label);
  font-size: 11px;
  font-weight: 500;
  letter-spacing: 0.18em;
}
```

### Variantes

| Classe | Fond | Bordure | Texte | Emploi |
|---|---|---|---|---|
| `--primary` | `--gf-accent` | aucune | `--gf-text-ink` | valider, accepter, jouer, rechercher |
| `--secondary` | transparent | 1 px `rgba(233, 238, 234, 0.18)` | `--gf-text` | commande ordinaire (téléporter, soigner, geler) |
| `--danger` | `--gf-danger-weak` | 1 px `--gf-danger-line` | `--gf-danger-text` | kicker, bannir, refuser, quitter une file |
| `--ghost` | transparent | aucune | `--gf-text-2` | lien de repli (« REFUSER »), option secondaire |
| `--selected` | `--gf-accent-weak` | 1 px `--gf-accent-line` | `--gf-accent` | choix courant dans une grille de boutons |

### États

| État | Rendu |
|---|---|
| repos | tel que ci-dessus |
| survol | fond éclairci (`--gf-accent-hover`) ou `--gf-surface-3` pour les variantes sombres |
| actif (clic) | fond à 85 % d'opacité, aucun déplacement |
| focus clavier | `outline: 2px solid var(--gf-accent); outline-offset: 3px` |
| désactivé | `opacity: .4`, `cursor: not-allowed`, aucun survol |
| attente | le libellé est remplacé, jamais un spinner tournant : « ENVOI… », « RECHERCHE… » |

### Règles

1. **Un seul bouton primaire par zone** (par panneau, par barre, par modale).
2. Deux boutons côte à côte sont de variantes différentes : un primaire et un
   secondaire, jamais deux pleins.
3. Le libellé est un verbe à l'infinitif ou un participe d'état
   (« ACCEPTER », « ACCEPTÉE », « VALIDER ») — pas de « OK ».
4. Le bouton occupe la largeur de son conteneur quand il la termine (CTA de
   carte, « RECHERCHER », « VALIDER ») ; il garde sa largeur au contenu quand il
   est une action de rangée.
5. Aucun bouton plus petit que 36 × 36 : une icône seule a 36 de côté.

## Bouton d'état

Un bouton qui reflète un état, non une action : « ✓ ACCEPTÉE », « ✕ UN JOUEUR
N'A PAS ACCEPTÉ ». Même géométrie que le bouton d'action, sans parallélogramme
pour les messages longs, et **non cliquable** après validation.

| État | Fond | Bordure | Texte |
|---|---|---|---|
| accepté | `--gf-accent-weak` | 1 px `--gf-accent` | `--gf-accent` |
| refusé | `--gf-danger-weak` | 1 px `--gf-danger` | `--gf-danger-text` |
| en attente | transparent | 1 px `rgba(233, 238, 234, 0.18)` | `--gf-text-2` |

Le glyphe (`✓`, `✕`) précède le libellé, dans la même taille.

## Panneau

Conteneur de base : le profil, l'escouade, le rail, une section de modale.

```css
.gf-panel {
  display: flex;
  flex-direction: column;
  gap: var(--gf-gap-section);
  padding: var(--gf-pad-panel);
  border: 1px solid var(--gf-line);
  border-radius: 0;
  background: var(--gf-surface);
}
```

Anatomie : en-tête (étiquette + titre + compteur à droite), corps, pied
d'actions. L'en-tête porte un filet de 1 px en bas quand le panneau contient une
liste.

| Partie | Style |
|---|---|
| étiquette | `--gf-label`, `--gf-text-2`, suivi d'une espace |
| titre | `--gf-display-m`, capitales |
| compteur (`1 / 4`, `1 / 48`) | `--gf-font-label` 11, `--gf-accent` ou `--gf-text-2` |
| séparateur | 1 px `rgba(233, 238, 234, 0.10)`, sans marge latérale |

## Carte

Une carte est un panneau cliquable, plus petit : une carte de mode, une carte de
partie, une carte d'arme.

```css
.gf-card {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 12px;
  padding: var(--gf-pad-card);
  border: 1px solid var(--gf-line);
  border-radius: 0;
  background: var(--gf-surface-2);
}

.gf-card--selected {
  border-color: var(--gf-accent-line);
  background: var(--gf-surface);
}

.gf-card--selected::before {
  content: "";
  position: absolute;
  inset: 0 0 auto 0;
  height: 4px;
  background: var(--gf-accent);
}
```

| État | Bordure | Fond | Marque |
|---|---|---|---|
| repos | 1 px `--gf-line` | `--gf-surface-2` | aucune |
| survol | 1 px `rgba(233, 238, 234, 0.18)` | `--gf-surface-3` | aucune |
| sélection | 1 px `--gf-accent-line` | `--gf-surface` | liseré supérieur de 4 px |
| annulée | 1 px `--gf-danger-line` | `--gf-surface` | liseré supérieur de 4 px danger |
| indisponible (« BIENTÔT ») | 1 px `--gf-line` | `--gf-surface` | texte en `--gf-text-3`, badge ambre, aucun survol |

### Carte de mode (lobby)

Quatre colonnes, 160 de haut, dans une barre en bas d'écran :

- ligne 1 : nom du mode en `--gf-display-s`, italique, capitales ;
- ligne 2 : description en `--gf-text-s`, deux lignes maximum ;
- pied : « 0 JOUEURS » en étiquette, badge `BIENTÔT` en ambre si le mode n'est
  pas jouable ;
- sélection : liseré supérieur, bordure d'accent, titre d'accent ;
- le CTA « JOUER » occupe l'emplacement à droite de la rangée, en 280 × 112, et
  rappelle le mode retenu sous son libellé (« REDZONE » en étiquette).

### Carte d'arme

| Partie | Hauteur / style |
|---|---|
| zone d'image | ratio 16:9, fond `--gf-surface-2`, image centrée à 80 % |
| nom | `--gf-display-s` (18 px dans une grille dense) |
| catégorie | `--gf-label` en `--gf-text-3` |
| actions | deux boutons compacts « EMPLACEMENT 1 » / « EMPLACEMENT 2 » sur une ligne |
| accessoires | bouton fantôme, aligné à gauche |
| badge | `EMPTY 1/2` ou `ÉQUIPÉ`, en haut à droite, fond accent, texte noir |

Une carte d'arme **ne change pas de hauteur** quand elle est sélectionnée : le
liseré est dessiné en `::before`, sans décaler le contenu.

## Rail de navigation

Menu pause, colonne de gauche, largeur 450.

| Élément | Style |
|---|---|
| titre de groupe | `--gf-label`, `--gf-text-3`, marge haute 24 |
| item | 450 × 44, texte `--gf-display-s` (18), capitales, italique |
| item courant | fond `--gf-accent`, texte noir, parallélogramme de 10 px de décalage |
| item survolé | fond `--gf-accent-weak`, texte `--gf-text` |
| item « à venir » | texte `--gf-text-3`, badge ambre à droite, non cliquable |
| item destructif | texte `--gf-danger` ; au survol, fond `--gf-danger-weak` |

Le rail est découpé par groupes séparés d'un filet de 1 px, avec leur titre en
petites capitales espacées (« PARTIE », « ÉQUIPEMENT », « ADMIN », « SERVEUR »).

## Onglets

### Onglet de navigation (barre haute)

| Propriété | Valeur |
|---|---|
| hauteur | 44 |
| texte | `--gf-display-s` (18), capitales, italique |
| espacement | 32 entre deux onglets |
| actif | texte `--gf-accent`, soulignement 2 px `--gf-accent` à 8 px sous le texte |
| inactif | texte `--gf-text-2`, survol `--gf-text` |
| à venir | texte `--gf-text-3` + taquet de 6 px |

Un onglet peut porter un taquet (`◆`) après son nom ; il ne porte pas de fond.

### Onglet de filtre (segmented)

```css
.gf-segment {
  height: var(--gf-control-m);
  padding: 0 20px;
  border: 1px solid var(--gf-line);
  border-radius: 0;
  background: transparent;
  color: var(--gf-text-2);
  font-family: var(--gf-font-label);
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}

.gf-segment[aria-selected="true"] {
  border-color: var(--gf-accent);
  background: var(--gf-accent);
  color: var(--gf-text-ink);
}
```

Une rangée de filtres se pose au-dessus d'une grille, alignée à gauche, hauteur
48, écart 8. L'onglet actif est **plein** ; les autres sont des rectangles à
filet. Aucun arrondi, même sur le premier et le dernier.

## Barre de progression segmentée

Jauge d'acceptation d'une partie ou de remplissage d'une file.

| Propriété | Valeur |
|---|---|
| hauteur | 14 |
| segments | 20 (un par joueur) |
| écart | 4 |
| seg. plein | `--gf-accent` + halo `--gf-accent-glow` sur le dernier |
| seg. vide | `rgba(233, 238, 234, 0.10)` |
| libellé | à droite, `--gf-font-label` 11, `--gf-text-2` : « 12 / 20 PRÊTS » |

```css
.gf-progress {
  display: flex;
  gap: 4px;
  height: 14px;
}

.gf-progress > span {
  flex: 1;
  background: rgba(233, 238, 234, 0.10);
}

.gf-progress > span[data-done="true"] { background: var(--gf-accent); }
```

Le nombre de segments suit le nombre de places, il ne dépasse jamais 20 sur une
carte. Une jauge sans dénominateur clair (chargement) est une barre continue.

## Barre de temps

Compte à rebours posé au bord inférieur d'une carte ou d'un bandeau.

| Propriété | Valeur |
|---|---|
| hauteur | 6 |
| position | collée au bord inférieur, pleine largeur de la carte |
| couleur | `--gf-accent`, puis `--gf-danger` sous 20 % |
| progression | `linear`, sur la durée réelle |

Le libellé du temps (« 17 s », « 00:42 ») est un **texte séparé**, en haut à
droite de la carte, `--gf-font-label` 12, `--gf-accent` ; il ne se superpose
jamais à la barre.

## Badge et pastille

Trois familles à ne pas confondre.

| Famille | Forme | Exemple | Couleurs |
|---|---|---|---|
| rôle | rectangle plein ou fileté, texte monospace 10/700 | `CHIEF`, `VOUS` | ambre sur `--gf-warn-weak`, ou accent |
| état | rectangle à filet, texte monospace 10/700 | `BIENTÔT`, `OBTENUE`, `EMPTY 1/2` | ambre (bientôt), accent (obtenu), `--gf-text-2` (neutre) |
| statut | pastille ronde de 6 + étiquette | `◆ CONNECTÉ`, `REDZONE` | accent (en ligne), danger (mode en cours), ambre (avertissement) |

Hauteur d'un badge : 20 ; rembourrage 8 ; interlettrage `0.14em` ; aucun
arrondi. Un badge ne dépasse jamais deux mots.

## Champ de recherche et champs de formulaire

| Propriété | Valeur |
|---|---|
| hauteur | 40 (recherche) / 48 (formulaire) |
| bordure | 1 px `rgba(233, 238, 234, 0.18)` |
| fond | transparent |
| texte | `--gf-text-m` ; le placeholder en `--gf-text-3` |
| icône | loupe à gauche, 20 px, `--gf-text-3` ; croix d'effacement à droite |
| focus | bordure `--gf-accent`, pas d'ombre, pas de halo |
| erreur | bordure `--gf-danger`, message en `--gf-text-s` sous le champ |

Le champ de recherche d'une grille occupe 300 à 360 de large et s'aligne à
droite de l'en-tête. Le libellé d'un champ de formulaire est une étiquette de
11 au-dessus, jamais un placeholder qui sert de libellé.

## Liste et ligne de liste

Ligne de joueur (admin, escouade) :

| Propriété | Valeur |
|---|---|
| hauteur | 56 |
| avatar | 36 × 36, carré plein d'accent, initiale en noir |
| nom | `--gf-display-s` (18), capitales, italique désactivé |
| méta | `--gf-font-label` 11, `--gf-text-3` : ping, identifiant, état |
| séparateur | 1 px `--gf-line`, entre les lignes seulement |
| survol | fond `--gf-surface-3` |
| sélection | fond `--gf-accent-weak`, filet gauche de 2 px `--gf-accent` |
| pied de liste | compteur « 1 / 48 » en étiquette, à droite |

Une liste vide affiche un texte centré en `--gf-text-3` (« Aucun joueur »), pas
un panneau blanc.

## Ligne de réglage

Une ligne d'un panneau de réglages : le libellé et son aide à gauche, la commande
à droite. La ligne ne se clique pas ; la commande qu'elle porte agit seule.

Anatomie : libellé, aide facultative, puis commande
([interrupteur](#interrupteur), [curseur](#curseur), bouton de la charte,
[touche](#touche-de-liste)).

| Propriété | Valeur |
|---|---|
| hauteur minimale | 56, comme une [ligne de liste](#liste-et-ligne-de-liste) |
| rembourrage vertical | 8 (`--gf-gap-row`) |
| écart entre le texte et la commande | 24 (`--gf-gutter`) ; 16 sous 1600 px |
| séparateur | 1 px `--gf-line`, entre deux lignes seulement |
| libellé | `--gf-display-s` (22 / 26), capitales, 800, droit, `--gf-text` |
| aide | `--gf-text-s` (12 / 18), 500, `--gf-text-2`, largeur maximale 70 `ch` |
| survol | aucun : la ligne n'est pas cliquable |

Le libellé est un nom de ligne de liste : affiche, en capitales, sans italique.
Une ligne sans aide ne garde que son libellé.

Une commande de bouton reste compacte, à 36 (`--gf-control-s`) : `.btn.small`
(34 dans `hub.css`) y revient à 36 sur une ligne de réglage.

```css
.set-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--gf-gutter);
  min-height: 56px;
  padding: var(--gf-gap-row) 0;
}

.set-row + .set-row {
  border-top: 1px solid var(--gf-line);
}
```

## Interrupteur

Bascule d'un réglage actif ou inactif, en commande de
[ligne de réglage](#ligne-de-réglage). C'est un `button role="switch"` : `aria-checked`
donne l'état, et le texte le redit, « ACTIVÉ » ou « DÉSACTIVÉ ».

| Propriété | Valeur |
|---|---|
| hauteur | 36 (`--gf-control-s`) |
| largeur | 128, fixe : les deux libellés ne décalent pas la ligne |
| rembourrage horizontal | 16 |
| texte | `--gf-font-label` 11 (`--gf-label`), 700, capitales, interlettrage `0.18em` |
| bordure | 1 px `--gf-line-strong` ; coins vifs |

| État | Rendu |
|---|---|
| activé (`aria-checked="true"`) | fond `--gf-accent-weak`, bordure 1 px `--gf-accent`, texte `--gf-accent` |
| désactivé (`aria-checked="false"`) | fond transparent, bordure 1 px `--gf-line-strong`, texte `--gf-text-2` |
| survol | désactivé : fond `--gf-surface-3`, texte `--gf-text` ; activé : bordure et texte `--gf-accent-hover` |
| clic | opacité 85 %, aucun déplacement |
| focus clavier | `outline: 2px solid var(--gf-accent); outline-offset: 3px` |
| attente (désactivé) | opacité 40 %, curseur par défaut, aucun survol |

Règles :

1. L'état ne change qu'à la réponse du jeu : pendant l'attente, l'interrupteur
   est désactivé et garde son état. Le libellé d'attente de la charte (« ENVOI… »)
   n'est pas repris, faute de texte fourni par le jeu.
2. L'accent marque l'état activé, et rien d'autre dans ce composant.
3. Le texte redit l'état : la couleur ne le porte jamais seule.

```css
.set-switch {
  width: 128px;
  height: var(--gf-control-s);
  padding: 0 16px;
  border: 1px solid var(--gf-line-strong);
  border-radius: 0;
  background: transparent;
  color: var(--gf-text-2);
  font-family: var(--gf-font-label);
  font-size: var(--gf-label);
  font-weight: 700;
  letter-spacing: 0.18em;
  text-transform: uppercase;
}

.set-switch[aria-checked="true"] {
  border-color: var(--gf-accent);
  background: var(--gf-accent-weak);
  color: var(--gf-accent);
}

.set-switch:disabled {
  opacity: 0.4;
  cursor: default;
}
```

## Curseur

Réglage continu de 0 à 100 (`input type="range"`), en commande de
[ligne de réglage](#ligne-de-réglage) : le curseur, puis la valeur en pourcentage.

Anatomie : une piste (`.set-piste`) qui empile le fond de piste, le niveau
rempli (`.set-niveau`) et le curseur natif, dont seul le pouce se voit.

| Propriété | Valeur |
|---|---|
| largeur de la piste | 240 |
| hauteur de la zone de saisie | 16 |
| fond de piste | 4 px, pleine largeur, `--gf-line-strong` |
| niveau rempli | 4 px, `--gf-accent`, large de `--niveau` (« 20% ») |
| pouce | carré de 12, sans bordure, `--gf-text-2` ; survol `--gf-text` |
| focus clavier | `outline: 2px solid var(--gf-accent); outline-offset: 3px` |
| écart curseur / valeur | 12 (`--gf-gap`) |
| valeur | `--gf-font-label` 14 (`--gf-text-m`), 500, `--gf-text`, chiffres tabulaires, largeur fixe de 6 `ch`, alignée à droite |

Règles :

1. Le niveau rempli est un élément à part, jamais un dégradé peint sur la
   piste (interdit sur un contrôle), ni une ombre. Le JavaScript pose
   `--niveau` sur la piste ; son coupé, le niveau tombe à 0 et le pouce reste
   sur le volume réglé.
2. La valeur a une largeur fixe : « 5 % » et « 100 % » ne décalent rien.
3. Écart connu : le curseur de volume de la barre haute (`.lobby-volume-range`,
   `finitions.css`) peint son niveau par dégradé. Il déroge à cette règle et
   reste à reprendre.

```css
.set-piste {
  position: relative;
  width: 240px;
  height: 16px;
}

.set-piste::before,
.set-niveau {
  position: absolute;
  top: 6px;
  left: 0;
  height: 4px;
  pointer-events: none;
}

.set-piste::before {
  content: "";
  width: 100%;
  background: var(--gf-line-strong);
}

.set-niveau {
  width: var(--niveau, 0%);
  background: var(--gf-accent);
}

.set-range {
  -webkit-appearance: none;
  appearance: none;
  position: relative;
  width: 100%;
  height: 16px;
  background: transparent;
  cursor: pointer;
}

.set-range::-webkit-slider-runnable-track {
  height: 4px;
  background: transparent;
}

.set-range::-webkit-slider-thumb {
  -webkit-appearance: none;
  appearance: none;
  width: 12px;
  height: 12px;
  margin-top: -4px;
  border-radius: 0;
  background: var(--gf-text-2);
}
```

## Modale

Pop-up centrée, voile sombre, un seul état affiché à la fois (la maquette
présente les trois états côte à côte, c'est une planche de dessin).

| Propriété | Valeur |
|---|---|
| voile | `rgba(4, 7, 5, 0.72)`, sans flou |
| largeur | 720 (simple) ou 1320 (trois colonnes) |
| fond | `--gf-surface` |
| bordure | 1 px `--gf-line` |
| disposition | étiquette + titre + sous-titre, corps, note de bas, actions |
| titre | `--gf-display-l` (40), capitales, italique |
| actions | alignées à droite, primaire en dernier |

La modale ne dépasse jamais 80 % de la hauteur d'écran ; au-delà, son corps
défile et l'en-tête reste fixe. La fermeture se fait par `ÉCHAP` et par un
bouton explicite ; le clic sur le voile ne ferme **pas** une modale qui attend
une décision.

## Compteur (indicateur chiffré)

Bloc « K/D », « VICTOIRES », « PING ».

| Partie | Style |
|---|---|
| étiquette | `--gf-label`, `--gf-text-3` |
| valeur | `--gf-display-s` (22), `--gf-text`, chiffres tabulaires |
| valeur absente | `–` (tiret cadratin) en `--gf-text-3` |

Les compteurs d'un même groupe s'alignent sur une grille de 2 ou 3 colonnes,
avec 1 px de séparation verticale et 16 de rembourrage.

## Trèfles (monnaie du jeu)

Le trèfle 🍀 est le seul emoji de l'interface : il est le symbole de la monnaie,
demandé tel quel par le propriétaire. Il précède toujours un montant ou un
multiplicateur, jamais un titre.

| Composant | Où | Style |
|---|---|---|
| solde | barre haute du lobby, avant Amis / Paramètres | bouton de 40 px, `--gf-surface`, filet 1 px, montant en monospace 15 gras ; clic : onglet Caisses |
| multiplicateur | carte `.panel` 12 px sous le profil (haut gauche), à sa largeur exacte (suit `#profile-panel` et se cache avec lui) | liseré gauche 4 px `--gf-accent`, surtitre « MULTIPLICATEUR » et titre « GAINS DE TRÈFLES », valeur monospace 22 en `--gf-accent` dans une pastille, barre de 6 px jusqu'au prochain palier, temps de jeu et temps restant en monospace 10 |

## Caisse

Carte de caisse (onglet Caisses) : liseré supérieur de 4 px à la couleur de la
caisse (donnée : gris, bleu, jaune), nom en capitales, prix en monospace,
liste des armes avec un filet gauche à la couleur de leur rareté (commun gris
`#8d9a91`, rare `#5ab8ff`, épique `#a98bff`, légendaire `#f5d63d`) et le
pourcentage de chance. Le bouton OUVRIR est un bouton d'action (parallélogramme,
accent). L'ouverture fait défiler une seule fois une bande de tuiles qui
ralentit jusqu'à l'arme tirée par le serveur ; la tuile gagnée prend le halo
d'accent. Aucune boucle, aucun clignotement.

## Barre de touches

Rappel des commandes, en bas d'un écran.

| Propriété | Valeur |
|---|---|
| hauteur | 48 |
| disposition | rangée centrée, écart 24 |
| touche | carré de 20 × 20, bordure 1 px, texte `--gf-font-label` 10 |
| libellé | `--gf-label` 10, `--gf-text-2`, écart 8 après la touche |

Une touche souris porte le nom du bouton (« CLIC GAUCHE », « CLIC DROIT ») ;
aucun pictogramme de souris.

### Touche de liste

Touche d'une [ligne de réglage](#ligne-de-réglage) (`kbd.set-key`) : la touche
seule, alignée à droite. Elle a la taille de la touche de barre, mais s'élargit
au nom (« CLIC GAUCHE », « PERSONNALISÉE ») sans jamais passer à la ligne.

| Propriété | Valeur |
|---|---|
| hauteur | 20, comme la touche de barre |
| largeur minimale | 20 (égale à la hauteur), puis selon le texte |
| rembourrage horizontal | 8 de chaque côté |
| bordure | 1 px `--gf-line-strong` ; coins vifs |
| texte | `--gf-font-label` 10 (`--gf-micro`), 700, capitales, interlettrage `0.14em`, `--gf-text` |
| retour à la ligne | jamais (`white-space: nowrap`) |

```css
.set-key {
  min-width: 20px;
  height: 20px;
  padding: 0 8px;
  border: 1px solid var(--gf-line-strong);
  border-radius: 0;
  color: var(--gf-text);
  font-family: var(--gf-font-label);
  font-size: var(--gf-micro);
  font-weight: 700;
  letter-spacing: 0.14em;
  text-transform: uppercase;
  white-space: nowrap;
}
```

## Filigrane de scène

Texte centré qui signale ce qu'on voit derrière l'interface. Une annotation
de maquette (« [ JEU EN ARRIÈRE-PLAN — FL OU ] ») ne s'affiche jamais en jeu :
derrière le menu pause, la scène vide laisse simplement voir le jeu.

- `--gf-font-label` 11, `--gf-text-3`, interlettrage `0.22em`, capitales ;
- jamais au-dessus d'une zone cliquable : `pointer-events: none` ;
- un seul filigrane par écran.

## Toast (notification)

Absent des maquettes mais présent dans le dépôt (`#toasts`) : il se réaligne.

| Propriété | Valeur |
|---|---|
| largeur | 420 maximum |
| fond | `--gf-surface-2` |
| bordure | 1 px `--gf-line` |
| filet gauche | 2 px, couleur d'état (accent, danger, ambre) |
| texte | `--gf-text-s` |
| durée | 4 s, empilement vertical, écart 8 |

Aucun arrondi, aucune ombre floue.
