# Charte graphique

Direction visuelle des interfaces du serveur, tirée des maquettes de référence.
Toute page NUI s'y conforme ; ce qui n'y figure pas se décide avec ce document
avant d'être codé.

## Principe directeur

L'interface se lit comme un **terminal d'équipement** : fond noir-vert, surfaces
sourdes superposées, un seul accent électrique qui montre où aller, une
typographie d'affiche pour les titres et une monospace pour les chiffres. Rien
ne brille par décoration : si un élément est vert, c'est qu'il agit ou qu'il
progresse.

Trois conséquences pratiques, qui expliquent la plupart des règles ci-dessous :

- le contraste porte la hiérarchie, pas les ombres ni les arrondis ;
- l'accent est rare, donc il attire l'œil immédiatement ;
- tout est mesurable sur une grille, donc deux pages différentes se ressemblent
  sans se copier.

## Couleurs

### Surfaces

| Jeton | Valeur | Rôle |
|---|---|---|
| `--gf-bg` | `#040705` | fond de page, derrière la scène 3D |
| `--gf-surface` | `#080d0a` | panneau standard (profil, escouade, rail, carte) |
| `--gf-surface-2` | `#0b110d` | panneau surélevé, en-tête de carte, zone d'image |
| `--gf-surface-3` | `#101712` | survol d'une zone cliquable neutre *(dérivé)* |

Les trois premières valeurs sont relevées sur les maquettes ; la quatrième est
calculée (`#0b110d` éclairci d'un cran) pour couvrir l'état de survol, absent
des maquettes.

### Texte

| Jeton | Valeur | Rôle | Contraste sur le fond |
|---|---|---|---|
| `--gf-text` | `#e9eeea` | titres, valeurs, texte principal | 17,2:1 |
| `--gf-text-2` | `#bfc9c2` | texte courant, descriptions, libellés au repos | 11,9:1 |
| `--gf-text-3` | `#8d9a91` | texte désactivé, filigrane, mentions *(dérivé)* | 6,9:1 |
| `--gf-text-ink` | `#040705` | texte posé **sur** l'accent ou le danger | 15,1:1 |

### Accent (action, positif)

| Jeton | Valeur | Rôle |
|---|---|---|
| `--gf-accent` | `#3dff57` | action principale, état positif, sélection |
| `--gf-accent-hover` | `#5cff72` | survol d'un contrôle d'accent *(dérivé)* |
| `--gf-accent-weak` | `rgba(61, 255, 87, 0.12)` | fond d'une ligne ou d'un onglet sélectionné |
| `--gf-accent-line` | `rgba(61, 255, 87, 0.45)` | filet d'accent sur une carte non active |
| `--gf-accent-glow` | `rgba(61, 255, 87, 0.35)` | halo du contrôle actif, sans autre usage |

Les maquettes n'emploient pas de teintes figées : les fonds verts mesurés
(`#0d2612`, `#0c2611`, `#123f19`) sont exactement `rgba(61, 255, 87, 0.12)` et
`0.18` posés sur `--gf-surface`. La charte formalise donc **l'alpha**, pas la
couleur : une teinte se compose toujours par transparence sur la surface, elle
ne se code jamais en dur.

### Danger (refus, destruction, sortie)

| Jeton | Valeur | Rôle |
|---|---|---|
| `--gf-danger` | `#ff4d5e` | refus, action destructive, minuteur écoulé |
| `--gf-danger-text` | `#ff7a87` | texte de danger sur fond sombre |
| `--gf-danger-weak` | `rgba(255, 77, 94, 0.12)` | fond d'un bouton destructif au repos |
| `--gf-danger-line` | `rgba(255, 77, 94, 0.45)` | liseré supérieur d'une carte annulée |

Contraste de `#ff4d5e` sur le fond : 6,2:1, au-dessus du seuil AA (4,5:1). Le
rouge reste lisible pour un texte court ; il ne sert jamais de texte long.

### Avertissement (réservé à l'administration)

| Jeton | Valeur | Rôle |
|---|---|---|
| `--gf-warn` | `#f5c84b` | liseré et titre des écrans d'administration, badge « BIENTÔT », badge de rôle |
| `--gf-warn-weak` | `rgba(245, 200, 75, 0.12)` | fond d'un badge d'avertissement |

L'ambre est la **marque de l'administration** : les maquettes des écrans staff
en portent un liseré en haut de page et un titre ambre, les écrans joueur jamais.
Il sert aussi aux badges « BIENTÔT » et au badge de chef d'escouade.

### Couleurs de données

Les skins d'armes (écran « ARMES ») ont chacun leur couleur. Ce sont des
**données**, pas des jetons d'interface : elles viennent du serveur et ne
peignent qu'une carte, un cadre ou une pastille.

| Nom | Valeur |
|---|---|
| bleu | `#5ab8ff` |
| vert | `#3dff57` |
| orange | `#ff8a3d` |
| rose | `#ff6fb5` |
| violet | `#a98bff` |
| jaune | `#f5d63d` |
| rouge | `#ff4d5e` |

Une couleur de donnée ne devient jamais la couleur d'un bouton, d'un onglet ou
d'un panneau.

### Couleurs de jauge et de côté (HUD de combat)

Décidées par l'[ADR 0010](../adr/0010-hud-combat-jauges-et-trefle.md). Ce
sont aussi des **données** : elles peignent une jauge, une pastille d'icône ou
le bloc de score d'un côté, jamais un bouton ni un panneau.

| Jeton | Valeur | Emploi |
|---|---|---|
| `--gf-accent` | `#3dff57` | jauge de **vie** (rouge `--gf-danger` sous 25) |
| `--gf-armour` | `#4ea8ff` | jauge de **kevlar** et sa pastille d'icône |
| couleur du côté | envoyée par le mode | bloc de score du bandeau du haut (équipes rouge / bleue de l'Attaque, kills en vert et morts en gris de la Redzone) |

### Règles d'emploi

1. **Un seul accent par vue.** Si le danger est présent, l'accent reste
   discret : le vert marque l'action, le rouge marque le refus, les deux ne se
   disputent pas l'écran.
2. **Le vert ne décore pas.** Pas de titre vert, pas de bordure verte « jolie »,
   pas de dégradé vert. Vert = action, sélection, progression, succès.
3. **Le rouge ne menace pas.** Un bouton rouge est destructif ou irréversible
   (quitter, bannir, refuser). Un simple échec de formulaire se dit en texte,
   pas en fond rouge.
4. **Les surfaces ne changent jamais de teinte.** Pas de panneau brun, bleu ou
   violet : le fond reste dans la gamme `#040705` → `#101712`.
5. **Pas de couleur hors charte**, y compris pour un mode de jeu : un mode se
   distingue par son nom, son badge et sa couleur de donnée, pas par un
   habillage.

## Typographie

### Familles et rôles

| Rôle | Famille | Graisse / style | Emploi |
|---|---|---|---|
| Affiche | **Saira Condensed** | 800, italique | titres d'écran, titres de carte, libellés des boutons d'action, chiffres de compte à rebours |
| Étiquette | **JetBrains Mono** | 500 à 700, droit | eyebrows, en-têtes de colonnes, valeurs techniques (ping, K/D, chrono), badges, touches |
| Texte | **Saira Condensed** | 400 et 500, droit | descriptions, aides, notes, contenu de liste |

Les deux familles sont sous licence SIL Open Font License : elles peuvent être
embarquées dans le dépôt et redistribuées. Le nom exact de la police des
maquettes n'est pas identifiable (les PNG ne portent aucune métadonnée) ; la
substitution est décrite au [§ Embarquement](#embarquement-des-polices) et se
remplace sans toucher au reste de la charte.

Pile de repli, si un fichier manque :
`"Saira Condensed", "Arial Narrow", "Segoe UI", system-ui, sans-serif` et
`"JetBrains Mono", "Consolas", "Courier New", monospace`.

### Échelle

Tailles exprimées en pixels à la référence 1920 × 1080.

| Jeton | Taille / interligne | Interlettrage | Casse | Emploi |
|---|---|---|---|---|
| `--gf-display-xl` | 52 / 50 | `-0.01em` | capitales | titre d'écran (« PARTIE TROUVÉE », « RECHERCHE DE PARTIE ») |
| `--gf-display-l` | 40 / 40 | `-0.01em` | capitales | titre de carte de partie, titre de modale |
| `--gf-display-m` | 28 / 30 | `0` | capitales | titre de section, « PAUSE », « ESCOUADE » |
| `--gf-display-s` | 22 / 26 | `0` | mixte | « Choisis ta partie », nom d'un mode dans une carte |
| `--gf-text-l` | 16 / 24 | `0` | mixte | texte d'introduction d'un écran |
| `--gf-text-m` | 14 / 21 | `0` | mixte | texte courant, descriptions |
| `--gf-text-s` | 12 / 18 | `0` | mixte | aides, notes de bas d'écran, libellés secondaires |
| `--gf-label` | 11 / 13 | `0.22em` | capitales | eyebrows, en-têtes, badges |
| `--gf-micro` | 10 / 13 | `0.14em` | capitales | numéros de version, touches, mentions légales |

Le titre d'affiche est **toujours** en capitales et italique ; le corps de texte
**jamais** en capitales (sauf un libellé de bouton ou une étiquette).

### Règles

1. **Un seul titre d'affiche par écran** : le titre de page. Le reste descend
   d'un cran dans l'échelle.
2. **Chiffres tabulaires** pour tout ce qui bouge ou s'aligne : chronos,
   compte à rebours, ping, K/D, scores (`font-variant-numeric: tabular-nums`).
3. **Interlettrage large réservé aux étiquettes** (11 px). Jamais sur un titre
   d'affiche : l'italique condensé se tient seul.
4. **La longueur de ligne du texte courant ne dépasse pas 70 caractères.**
5. **Pas de texte souligné**, sauf un lien réel. Pas de texte en majuscules
   pour un paragraphe.
6. **Le texte posé sur l'accent est noir** (`--gf-text-ink`), jamais blanc : le
   vert est trop lumineux pour du blanc.

### Embarquement des polices

Les fichiers se placent dans la ressource, sous `html/fonts/`, et se déclarent
une fois par page :

```css
@font-face {
  font-family: "Saira Condensed";
  src: url("../fonts/saira-condensed-400.woff2") format("woff2");
  font-weight: 400; font-style: normal; font-display: swap;
}
@font-face {
  font-family: "Saira Condensed";
  src: url("../fonts/saira-condensed-500.woff2") format("woff2");
  font-weight: 500; font-style: normal; font-display: swap;
}
@font-face {
  font-family: "Saira Condensed";
  src: url("../fonts/saira-condensed-800.woff2") format("woff2");
  font-weight: 800; font-style: normal; font-display: swap;
}
@font-face {
  font-family: "Saira Condensed";
  src: url("../fonts/gunfight-display-800-italic.woff2") format("woff2");
  font-weight: 800; font-style: italic; font-display: swap;
}
:root { font-synthesis-style: none; }
@font-face {
  font-family: "JetBrains Mono";
  src: url("../fonts/jetbrains-mono-500.woff2") format("woff2");
  font-weight: 500; font-style: normal; font-display: swap;
}
@font-face {
  font-family: "JetBrains Mono";
  src: url("../fonts/jetbrains-mono-700.woff2") format("woff2");
  font-weight: 700; font-style: normal; font-display: swap;
}
```

Six fichiers suffisent, 115 252 octets en woff2 (sous-ensemble latin, ~112 Ko).
Le fichier de licence de chaque famille accompagne les polices dans le dossier
(`OFL-saira-condensed.txt`, `OFL-jetbrains-mono.txt`) : la licence l'exige.
Aucun `@import`, aucun `https://fonts.…` : la règle
[N3](../regles-de-code.md) interdit toute dépendance externe dans une page NUI.

**Les titres penchés ont leur propre fonte.** L'éditeur de Saira Condensed ne
publie pas d'italique. Jusqu'au 3 décembre 2026, le navigateur penchait lui-même
les lettres droites, mais gardait leur largeur : le haut de la dernière lettre
dépassait de sa boîte, et toute boîte qui coupe (`overflow: hidden`, « … ») la
masquait. 23 textes mesurés en jeu étaient coupés, de 2 à 6 px.

`gunfight-display-800-italic.woff2` règle cela dans la fonte, donc pour tous les
textes écrits avec elle, présents et futurs :

- le dessin est celui de Saira Condensed 800, penché comme avant (14°) ;
- la dernière lettre d'un texte, ou d'une ligne, prend la place de ce qui dépasse ;
- l'écart entre les lettres et entre les mots ne change pas.

Pour écrire un texte penché, rien de spécial : `font-style: italic` avec
`--gf-font-display` ou `--gf-font-text`. **Ne jamais ajouter un `padding-right`
pour « sauver » la dernière lettre.** Un texte penché en `--gf-font-label` est
interdit : cette famille n'a pas de fonte penchée.
`font-synthesis-style: none` empêche le navigateur de pencher une fonte droite :
un oubli se voit (texte droit) au lieu de couper une lettre.

`tests/js/fonte_penchee.test.js` vérifie la fonte, lettre par lettre, et refuse
toute page qui embarque Saira Condensed ou penche du texte sans elle.

La fonte se fabrique avec `scripts/generer_fonte_penchee.py` (à relancer si
`saira-condensed-800.woff2` change), par exemple sans rien installer :

```bash
docker run --rm -v "$PWD:/d" -w /d python:3.13-slim sh -c   "pip install -q fonttools==4.69.1 brotli==1.2.1 && python scripts/generer_fonte_penchee.py"
```

Elle s'appelle « Gunfight Display » parce que sa licence réserve le nom « Saira »
à la version d'origine.

Limites connues :

- les lettres **absentes de la fonte** (cyrillique, grec, Š, Č, Ž…) sont
  dessinées par une police de Windows : un pseudo qui finit par l'une d'elles
  peut encore perdre 1 à 4 px, comme avant ;
- une ligne qui se termine par un **trait d'union** dans une boîte à la largeur
  exacte du mot peut perdre 1 à 2 px de ce trait ;
- un texte dessiné dans un `canvas` n'a pas la même largeur que dans la page
  (aucun n'utilise cette fonte aujourd'hui).

### Si le fichier source de la police apparaît

L'identité exacte de la police d'affiche des maquettes n'est pas prouvée. Si un
`.otf`/`.ttf`/`.woff2` d'origine est fourni :

1. le déposer dans `html/fonts/` et l'ajouter aux `@font-face` ;
2. remplacer la famille en tête de pile (`--gf-font-display`, `--gf-font-label`,
   `--gf-font-text` dans le bloc de jetons) ;
3. vérifier les largeurs : les tailles de l'échelle sont calibrées sur Saira
   Condensed, un titre peut alors déborder de 5 à 10 % ;
4. consigner le changement dans ce document et dans la PR.

## Espacement

### Échelle

Base 4 px, valeurs seules autorisées :

`4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48 · 64 · 96`

### Rôles

| Jeton | Valeur | Emploi |
|---|---|---|
| `--gf-margin` | 96 | marge latérale d'un écran plein |
| `--gf-gutter` | 24 | gouttière de la grille et entre deux panneaux |
| `--gf-gap` | 12 | entre deux contrôles d'une même rangée |
| `--gf-pad-panel` | 24 | rembourrage intérieur d'un panneau |
| `--gf-pad-card` | 20 | rembourrage intérieur d'une carte |
| `--gf-gap-section` | 40 | entre deux sections d'un panneau |
| `--gf-gap-row` | 8 | entre deux lignes d'une liste |

### Relevé des maquettes, ramené à 1920

Les maquettes sont des rendus réduits (1036 à 1528 px de large) du jeu en
1920 × 1080. Le tableau donne la mesure relevée puis la valeur retenue ; c'est
cette colonne qui fait foi.

| Élément | Relevé (image) | Référence 1920 | Jeton / règle |
|---|---|---|---|
| Carte de partie (popup) | 295 × 190 sur 1038 | 546 | 3 cartes + 2 gouttières |
| Gouttière entre cartes (popup) | 32 sur 1038 | 60 | écart large entre deux choix |
| Bouton « ACCEPTER » | 275 × 35 | 508 × 64 | hauteur 64 |
| Barre de progression | 8 de haut, segments de 10 + 2 | 14, 18 + 4 | voir [barres](composants.md#barre-de-progression-segmentée) |
| Liseré supérieur de carte | 2 | 4 | `--gf-accent-line`, 4 px |
| Barre de temps bas de carte | 3 | 6 | voir [barres](composants.md#barre-de-temps) |
| CTA « JOUER » (lobby) | 222 × 88 sur 1528 | 280 × 112 | hauteur 112 |
| Panneau de profil (lobby) | 255 sur 1528 | 320 | colonne fixe |
| Panneau d'escouade (lobby) | 290 sur 1528 | 364 | colonne fixe |
| Avatar carré | 47 sur 1528 | 60 | 60 × 60 |
| Item de rail (pause) | 251 × 24 sur 1073 | 450 × 44 | hauteur 44 |
| Filet vertical de rail | 3 sur 1073 | 5 | 5 px, pleine hauteur |
| Bouton de commande (admin) | 124 × 27 sur 1060 | 225 × 48 | hauteur 48 |
| Bouton compact (armes) | 124 × 19 sur 1058 | 225 × 36 | hauteur 36 |
| Carte d'arme (admin) | ≈137, pas de 147,5 | 249, pas de 268 | 6 colonnes |

Les valeurs retenues ne sont pas les mesures brutes : elles sont arrondies au
multiple de 4 le plus proche, puis figées comme jetons. Une page se règle sur
les jetons, pas sur une nouvelle mesure.

### Grille

Écran de référence 1920 × 1080, marges de 96, 12 colonnes, gouttière de 24 :

- largeur utile : `1920 − 2 × 96 = 1728` ;
- colonne : `(1728 − 11 × 24) / 12 = 122` ;
- une zone de 3 colonnes mesure `3 × 122 + 2 × 24 = 414` ; 4 colonnes, 560 ;
  6 colonnes, 852.

Les panneaux latéraux du lobby (320 et 364) et le rail du menu pause (450) sont
**hors grille** : ils sont fixes, collés aux bords, et le contenu central prend
la place restante.

### Zones d'écran

| Zone | Hauteur | Remarque |
|---|---|---|
| barre haute (logo, onglets, état) | 64 | filet de 1 px en bas |
| rail latéral (menu pause) | pleine hauteur | largeur 450, filet d'accent de 5 px à gauche |
| panneau latéral (profil, escouade) | selon contenu | largeur 320 ou 364 |
| barre de modes (lobby) | 160 | 4 cartes + CTA |
| barre de touches | 48 | centrée, en bas |

### Hauteurs de contrôle

Quatre hauteurs seulement, jamais une cinquième :

| Jeton | Valeur | Emploi |
|---|---|---|
| `--gf-control-s` | 36 | bouton compact, champ de recherche, badge cliquable |
| `--gf-control-m` | 48 | bouton standard, item de rail, onglet de filtre |
| `--gf-control-l` | 64 | bouton d'action dans une carte, CTA secondaire |
| `--gf-control-xl` | 112 | CTA d'écran (« JOUER ») |

### Densité aux petites résolutions

La référence est 1080p. En dessous de 1600 px de large, la page garde sa
composition et perd un cran : marges 64, `--gf-display-xl` à 40, gouttières 16,
texte courant à 13. Aucune réorganisation, aucun empilement : les écrans du jeu
sont larges, pas étroits.

## Formes et ornements

### Angles

**Aucun arrondi.** Ni carte, ni bouton, ni panneau, ni champ, ni modale. Les
maquettes sont entièrement à angles vifs ; les 8 à 18 px actuels sont l'écart le
plus visible avec elles. Seules exceptions écrites : un point d'état est un
cercle, et une barre de progression arrondit ses extrémités de 1 px si le
rendu l'exige.

### Filets et liserés

| Élément | Épaisseur | Couleur |
|---|---|---|
| bordure de panneau ou de carte | 1 px | `rgba(233, 238, 234, 0.10)` |
| bordure forte (séparateur de zone) | 1 px | `rgba(233, 238, 234, 0.18)` |
| liseré supérieur d'une carte active | 4 px | `--gf-accent` |
| liseré supérieur d'une carte annulée | 4 px | `--gf-danger` |
| filet vertical de rail | 5 px | `--gf-accent` |
| soulignement d'onglet actif | 2 px | `--gf-accent` |
| bordure de bouton secondaire | 1 px | `rgba(233, 238, 234, 0.18)` |

Un filet d'accent ne fait jamais le tour d'un élément : il marque un côté (haut
d'une carte, gauche d'un rail, bas d'un onglet).

### Parallélogramme

Signature des boutons d'action. L'arête supérieure est décalée de **20 % de la
hauteur** vers la droite ; les deux arêtes verticales restent parallèles.

```css
.gf-btn-primary {
  clip-path: polygon(0.2em 0, 100% 0, calc(100% - 0.2em) 100%, 0 100%);
}
```

`0.2em` placé sur un élément dont la hauteur vaut 1em donne exactement le
décalage mesuré (7 px pour 35, 16 px pour 88). Le rembourrage horizontal gauche
gagne le décalage, sinon le texte paraît collé à l'arête.

Emploi : bouton d'action principale, CTA d'écran, bouton d'action dans une
carte, badge de sélection d'un mode. **Jamais** sur un bouton de commande
ordinaire, un onglet, un champ, ni un panneau.

### Barres

- **Barre de progression segmentée** : 20 segments pour une jauge de 20 joueurs,
  segments pleins en accent, vides en `rgba(233, 238, 234, 0.10)`, hauteur 14,
  écart 4, libellé « 12 / 20 PRÊTS » à droite en monospace 11.
- **Barre de temps** : fine (6 px), pleine largeur utile de la carte, posée au
  bord inférieur, se vide de droite à gauche en `--gf-accent`, passe en
  `--gf-danger` sous 20 % restant.

### Glyphes et marqueurs

| Symbole | Emploi | Remarque |
|---|---|---|
| `◆` | statut « en ligne », désignation d'une catégorie dans un onglet | toujours suivi d'une espace insécable |
| `♠` | rappel du mode de jeu dans une carte de partie | petit, couleur d'étiquette |
| `✓` / `✕` | acceptation / refus | dans un bouton d'état, jamais seuls |
| `→` | navigation, « voir la suite » | taille de l'étiquette |
| `·` | séparateur de valeurs (« ATTAQUE DE ZONE · 20 JOUEURS ») | avec espaces |
| `[ … ]` | filigrane d'arrière-plan | en `--gf-text-3` |

Les glyphes sont des caractères de texte de la monospace, pas des icônes. Un
pictogramme réel (loupe, croix de fermeture) est un SVG en ligne de 16 ou 20 px,
trait de 1,5, `currentColor`.

### Trèfle

La monnaie du serveur a un logo unique : quatre feuilles vertes (`--gf-accent`)
séparées par un liseré de la surface, une tige, dans une pastille carrée
(`--gf-accent-weak`, filet `--gf-accent-line`). Il remplace l'emoji 🍀 partout
où un montant de trèfles s'affiche : carte « +N trèfles » du HUD (`gf_ui`),
solde, multiplicateur et prix des caisses du lobby (`gf_lobby/html/js/trefle.js`).
Un montant gagné s'affiche en affiche italique verte, précédé de `+`.

### Monogramme

Le logo est un carré plein d'accent, initiale en noir, suivi du nom en affiche
et du contexte en étiquette (`GUNFIGHT` / `LOBBY`). Taille 32 à la barre haute ;
il ne se colore jamais autrement.

## Effets

### Halo

Réservé au contrôle actif et à la barre en cours :

```css
box-shadow: 0 0 24px rgba(61, 255, 87, 0.35);
```

Jamais sur un panneau, une carte au repos, un texte ou une image.

### Pas de flou

Les panneaux sont **opaques**. Le `backdrop-filter: blur()` actuel du menu
disparaît : sur un fond presque noir il ne se voit pas, il coûte une passe de
composition par image, et il brouille le texte des panneaux superposés.

Les modales gardent un voile : `background: rgba(4, 7, 5, 0.72)` sur la zone
d'arrière-plan, sans flou.

### Vignette et scène

Le fond de page ne dessine rien : la scène 3D du lobby et le jeu lui-même
fournissent la vignette, les halos et le personnage. Une page ne pose pas de
dégradé radial pour « faire vivant ».

### Interdits

- dégradés (linéaires ou radiaux) sur un contrôle ;
- ombres portées floues ;
- `backdrop-filter` ;
- néon multicolore, contours lumineux ;
- images de fond dans un panneau ;
- animation en boucle permanente.

## Mouvement

### Durées et courbes

| Jeton | Valeur | Emploi |
|---|---|---|
| `--gf-fast` | 120 ms | survol, changement de couleur, apparition d'un badge |
| `--gf-base` | 180 ms | ouverture d'un panneau, bascule d'onglet |
| `--gf-slow` | 240 ms | apparition d'une modale, entrée d'un écran |
| `--gf-ease` | `cubic-bezier(0.2, 0.7, 0.2, 1)` | toutes les transitions |

### Transitions d'état

- **Compte à rebours** : la barre de temps se vide en `linear`, sur la durée
  réelle du compte à rebours ; elle vire au rouge sous 20 %.
- **Acceptations** : chaque segment s'allume en `--gf-fast`, avec le halo, au
  moment où le serveur confirme ; l'affichage ne devance jamais la réponse.
- **Refus** : l'arête supérieure de la carte passe de l'accent au danger en
  `--gf-base`, le bouton devient « ✕ UN JOUEUR N'A PAS ACCEPTÉ », sans
  secousse ni clignotement.
- **Sélection** : le fond passe à `--gf-accent-weak` en `--gf-fast`, le filet
  d'accent apparaît en même temps.

### Rien ne clignote

Aucune animation en boucle, aucun `pulse`, aucun `blink` : un élément qui
clignote dans une interface de jeu est lu comme une alarme. Une attente se dit
par un texte (« En attente des autres joueurs… ») ou par une barre, jamais par
un clignotement.
