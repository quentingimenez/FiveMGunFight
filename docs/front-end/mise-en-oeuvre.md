# Mise en œuvre

Comment appliquer la [charte](charte-graphique.md) sans casser les pages, dans
quel ordre, avec quelle preuve. Ce document est un mode d'emploi de migration :
il ne modifie rien par lui-même.

## Ce que la migration change, et ce qu'elle ne change pas

| Change | Ne change pas |
|---|---|
| couleurs, polices, tailles, rayons, ombres | identifiants du DOM (`#player-list`, `#play`, `#modes-bar`…) |
| géométrie des contrôles et des panneaux | protocole NUI (noms de rappels, forme des messages) |
| libellés visibles, quand la maquette en fixe un | données, droits, événements `gf:*` |
| structure d'une page seulement si la maquette l'impose | tests existants (ils doivent rester verts sans modification) |

Une page réalignée ne gagne **aucune** fonctionnalité : si la maquette montre un
écran qui n'existe pas (validation de partie), c'est un autre sujet, avec sa
propre PR et sa décision produit.

## 1. Les polices

1. Télécharger les deux familles sous licence SIL OFL :
   [Saira Condensed](https://fonts.google.com/specimen/Saira+Condensed) et
   [JetBrains Mono](https://www.jetbrains.com/lp/mono/). Le dépôt n'embarque
   que des fichiers `.woff2` déjà convertis et sous-ensemblés au latin.
   Saira Condensed n'ayant pas d'italique publiée, les titres penchés ont une
   fonte fabriquée pour ce dépôt — voir
   [§ Embarquement](charte-graphique.md#embarquement-des-polices).
2. Déposer dans la ressource, avec les deux licences :

   ```text
   html/fonts/saira-condensed-400.woff2
   html/fonts/saira-condensed-500.woff2
   html/fonts/saira-condensed-800.woff2
   html/fonts/gunfight-display-800-italic.woff2
   html/fonts/jetbrains-mono-500.woff2
   html/fonts/jetbrains-mono-700.woff2
   html/fonts/OFL-saira-condensed.txt
   html/fonts/OFL-jetbrains-mono.txt
   ```

   Ces six fontes pèsent 115 252 octets, soit environ 112 Ko.
3. **Déclarer chaque fichier dans `files {}` du `fxmanifest.lua`.** Un fichier
   présent dans `html/` mais absent de `files {}` n'est pas servi à la page, et
   `tests/test_depot.py` refuse cet écart.
4. Déclarer les `@font-face` dans le CSS de la page (bloc du
   [§ Embarquement](charte-graphique.md#embarquement-des-polices)).
5. Vérifier : la page s'ouvre hors ligne (aucune requête réseau), le titre
   s'affiche en condensé penché — pas en `Arial Narrow` de repli — et l'onglet
   Réseau des outils de développement ne montre aucune requête vers un domaine
   extérieur.

`font-display: swap` évite un titre invisible si un fichier tarde. Aucun
`@import` distant, aucun lien `https://fonts.…` : la règle
[N3](../regles-de-code.md) interdit toute dépendance extérieure.

## 2. Le bloc de jetons canonique

Source unique : ce bloc. Il se copie **à l'identique** en tête du CSS principal
de chaque page (`base.css`, `menu.css`, `style.css`…), avec en commentaire le
renvoi vers ce document. Il n'y a pas de fichier CSS partagé entre ressources
NUI : un `ui_page` ne charge que ses propres fichiers, et créer un paquet commun
imposerait une ressource supplémentaire (voir les options de
[l'ADR 0005](../adr/0005-charte-graphique-nui.md)).

```css
/* Charte graphique Gunfight — copie de docs/front-end/charte-graphique.md
   Ne pas modifier ici : toute évolution se fait dans le document, puis dans
   chaque page. */
:root {
  /* Surfaces */
  --gf-bg: #040705;
  --gf-surface: #080d0a;
  --gf-surface-2: #0b110d;
  --gf-surface-3: #101712;

  /* Filets */
  --gf-line: rgba(233, 238, 234, 0.10);
  --gf-line-strong: rgba(233, 238, 234, 0.18);

  /* Texte */
  --gf-text: #e9eeea;
  --gf-text-2: #bfc9c2;
  --gf-text-3: #8d9a91;
  --gf-text-ink: #040705;

  /* Accent */
  --gf-accent: #3dff57;
  --gf-accent-hover: #5cff72;
  --gf-accent-weak: rgba(61, 255, 87, 0.12);
  --gf-accent-line: rgba(61, 255, 87, 0.45);
  --gf-accent-glow: rgba(61, 255, 87, 0.35);

  /* Danger */
  --gf-danger: #ff4d5e;
  --gf-danger-text: #ff7a87;
  --gf-danger-weak: rgba(255, 77, 94, 0.12);
  --gf-danger-line: rgba(255, 77, 94, 0.45);

  /* Avertissement (administration) */
  --gf-warn: #f5c84b;
  --gf-warn-weak: rgba(245, 200, 75, 0.12);

  /* Polices */
  --gf-font-display: "Saira Condensed", "Arial Narrow", "Segoe UI", system-ui, sans-serif;
  --gf-font-label: "JetBrains Mono", "Consolas", "Courier New", monospace;
  --gf-font-text: "Saira Condensed", "Segoe UI", system-ui, sans-serif;

  /* Échelle typographique */
  --gf-display-xl: 52px;
  --gf-display-l: 40px;
  --gf-display-m: 28px;
  --gf-display-s: 22px;
  --gf-text-l: 16px;
  --gf-text-m: 14px;
  --gf-text-s: 12px;
  --gf-label: 11px;
  --gf-micro: 10px;

  /* Espacement */
  --gf-margin: 96px;
  --gf-gutter: 24px;
  --gf-gap: 12px;
  --gf-gap-row: 8px;
  --gf-gap-section: 40px;
  --gf-pad-panel: 24px;
  --gf-pad-card: 20px;

  /* Contrôles */
  --gf-control-s: 36px;
  --gf-control-m: 48px;
  --gf-control-l: 64px;
  --gf-control-xl: 112px;

  /* Mouvement */
  --gf-fast: 120ms;
  --gf-base: 180ms;
  --gf-slow: 240ms;
  --gf-ease: cubic-bezier(0.2, 0.7, 0.2, 1);

  /* Formes */
  --gf-radius: 0;
  --gf-shadow-glow: 0 0 24px var(--gf-accent-glow);
}

html,
body {
  margin: 0;
  background: var(--gf-bg);
  color: var(--gf-text-2);
  font: 400 var(--gf-text-m) / 1.5 var(--gf-font-text);
  -webkit-font-smoothing: antialiased;
}
```

Les anciens jetons (`--bg`, `--panel`, `--accent`…) ne se suppriment pas d'un
coup quand le CSS les utilise partout : ils sont **réaffectés** aux nouveaux
(`--panel: var(--gf-surface)`), puis retirés quand plus personne ne les lit.

## 3. Ordre de migration

Une ressource = une branche = une PR. L'ordre va du moins risqué au plus
visible, pour que chaque PR se vérifie facilement.

| # | Ressource | Écrans | Fichiers | Risque | État |
|---|---|---|---|---|---|
| 1 | `gf_admin` | G | `html/style.css`, `html/index.html` | faible : écran staff, isolé | ✅ #147 |
| 2 | `gf_menu` | D, E, F | `html/css/menu.css`, `html/index.html`, libellés de `js/app.js` | moyen : plusieurs vues dans une page | ✅ #149 |
| 3 | `gf_lobby` | C, B (partiel) | `html/css/base.css`, `modes.css`, `squad.css`, `creator.css`, `customization.css` | élevé : écran le plus vu, cinq feuilles | ✅ #152 |
| 4 | `gf_ui` | HUD, résultats | `html/style.css` | moyen : rendu en jeu | ✅ #154 |
| 5 | `gf_maps`, `gf_vehicles`, `gf_screen` | cartes, véhicules, sélection staff | `html/style.css` | faible : panneaux rares | ✅ #153 |

La campagne est terminée : les sept ressources NUI portent les jetons `--gf-*`,
les polices embarquées et un accent unique. Ce qui reste ne relève pas de
l'habillage : l'écran A et les filtres `PERFO` / `RAM` / `CLASSÉS` n'existent
pas côté serveur (décision produit), et aucune capture de référence n'est
versionnée (chantier C14 de [`../chantiers-techniques.md`](../chantiers-techniques.md)).

L'écran A (validation de partie) ne s'ajoute pas à cette liste : il n'existe pas
côté serveur.

## 4. Travail sur une page

1. **Lire la maquette** de l'écran dans [`ecrans.md`](ecrans.md) et relever les
   zones, pas les détails : couleur, taille, rayon se déduisent des jetons.
2. **Remplacer les jetons**, réaffecter les anciens, retirer les
   `border-radius`, les `box-shadow` décoratives et les `backdrop-filter`.
3. **Reprendre les composants** un par un depuis [`composants.md`](composants.md) :
   boutons d'abord, puis panneaux et cartes, puis barres et badges.
4. **Charger les polices** et basculer les familles sur `--gf-font-display`,
   `--gf-font-label`, `--gf-font-text`.
5. **Aligner les libellés** sur la maquette quand elle en fixe un.
6. **Capturer** avant/après en 1920 × 1080 et consigner la preuve (§ 5).

Ne pas réécrire le HTML au-delà du nécessaire : chaque identifiant retiré est un
`js/` cassé. Les classes utilitaires nouvelles portent le préfixe `gf-`.

## 5. Preuve attendue

Une PR de réalignement fournit :

- une **capture avant** et une **capture après** de chaque écran touché, en
  1920 × 1080, prises avec `scripts/capturer-jeu.ps1` ou
  `python scripts/verifier_nui.py` ;
- le **journal client** de la page ouverte, sans erreur ;
- pour les pages du lobby, le menu et l'admin, la sortie de
  `python scripts/verifier_nui.py` (ouverture, capture, fermeture, aucune
  erreur console) ;
- la liste des **huit critères d'acceptation** de
  [`ecrans.md`](ecrans.md#critères-dacceptation-dune-page-réalignée), cochés un
  par un.

Quand une référence PNG est versionnée, la comparaison se fait par indice
SSIM :

```bash
python scripts/comparer_rendu.py capture.png reference.png --config config.json
```

avec un fichier de configuration qui masque le personnage animé :

```json
{"seuil": 0.90, "largeur": 320, "masques": [[0.40, 0.15, 0.60, 0.95]],
 "description": "lobby, personnage masqué"}
```

Le script sort en code 0 si l'indice atteint le seuil. Un chiffre de similarité
vaut mieux qu'un avis ; il ne remplace pas la lecture de la capture.

## 6. Pièges vérifiés

- **`clip-path` coupe le contour de focus.** L'`outline` d'un bouton en
  parallélogramme est rogné. Poser le contour sur un conteneur, ou utiliser
  `box-shadow: inset 0 0 0 2px var(--gf-accent)`.
- **`text-transform: uppercase` change l'apparence, pas le texte.** Les
  libellés déjà en capitales dans le HTML restent tels quels ; un lecteur
  d'écran lit la casse réelle.
- **Chiffres non tabulaires = chrono qui tremble.** Poser
  `font-variant-numeric: tabular-nums` sur tout compteur.
- **`backdrop-filter` coûte une passe par image** et ne se voit pas sur fond
  noir : il ne revient pas.
- **Texte sur l'accent en blanc = illisible** (contraste 1,3:1) : noir
  `--gf-text-ink`.
- **Un texte penché par le navigateur perd sa dernière lettre.** La fonte penchée
  l'évite : voir [§ Embarquement](charte-graphique.md#embarquement-des-polices).
- **Une police absente retombe en `Arial Narrow`** sans avertissement visible :
  vérifier la capture, pas la console.
- **Deux `<style>` qui définissent `:root`** : la dernière gagne en silence. Le
  bloc de jetons ne se duplique pas dans une page, une seule fois en tête du CSS
  principal.
- **Sous 1600 px de large**, appliquer la densité réduite du
  [§ Espacement](charte-graphique.md#densité-aux-petites-résolutions) ; ne pas
  réorganiser la page.

## 7. Ce qui reste à décider

| Sujet | Pourquoi ce n'est pas tranché |
|---|---|
| règle d'acceptation de partie (écran A) | décision produit : délai, exclusion d'un joueur absent, recomptage, retour en file |
| filtres `PERFO` / `RAM` / `CLASSÉS` (écran B) | aucune notion équivalente côté serveur aujourd'hui |
| police exacte des maquettes | aucun fichier source fourni ; la substitution est documentée |
| échelle aux résolutions autres que 1080p | aucune maquette ; la règle de densité est une proposition à valider en jeu |
| partage des jetons entre ressources | tranché par l'[ADR 0005](../adr/0005-charte-graphique-nui.md) en faveur de la duplication ; une ressource commune se rouvrirait par un nouvel ADR si la duplication devient ingérable |

Ces points se tranchent avant la PR concernée, pas pendant.

