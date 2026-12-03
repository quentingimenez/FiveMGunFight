# ADR 0020 — Préférences d'affichage gardées sur le poste, possédées par gf_ui

- **Statut** : accepté le 2026-12-03
- **Date** : 2026-12-03
- **Décideurs** : propriétaire du dépôt (décision prise en conversation)

## Contexte

Le panneau Paramètres du lobby doit permettre au joueur de couper trois éléments
de l'écran de combat : le marqueur de touche, le fil des éliminations et la
killcam (ADR [0012](0012-killcam-video-pov.md)). Il doit aussi lui montrer les
touches qu'il a réglées. Trois contraintes décident où ces réglages vivent :

- un réglage d'affichage ne concerne que l'écran du joueur, et c'est `gf_ui` qui
  dessine le HUD ;
- le serveur n'a besoin que de la killcam : c'est lui qui annonce le clip, qui
  fait attendre la réapparition et qui relaie le clip ;
- FiveM gère déjà les touches (Échap > Paramètres > Raccourcis clavier > FiveM),
  et un script ne peut pas modifier la sensibilité de la souris de GTA.

## Options

1. **Table en base, côté serveur** : rejetée. Elle ajoute une table, une
   migration (`gf_db`), des événements réseau à valider et une lecture à chaque
   connexion, pour un réglage qui ne regarde que le poste.
2. **Chaque ressource garde ses propres réglages** : rejetée. Le marqueur et le
   fil sont dessinés par `gf_ui` ; les autres ressources devraient recopier le
   réglage et le resynchroniser.
3. **`gf_ui` possède les préférences, en KVP sur le poste** : retenue. Le KVP suit
   le poste sans passer par la base. Le serveur n'en reçoit que la préférence
   `killcam`, et seulement quand elle est coupée.
4. **Touches modifiables dans le lobby** : rejetée. FiveM les gère déjà ; un
   second réglage créerait deux sources de vérité. Le lobby les lit seulement
   (rubrique COMMANDES, en lecture seule).
5. **Réglage de la sensibilité** : impossible. Un script FiveM ne peut pas
   modifier la sensibilité de GTA ; la rubrique n'existe donc pas.

## Décision

- Les préférences `hitmarker`, `killfeed` et `killcam` sont gardées sur le poste
  du joueur, dans le KVP `gf_ui:prefs` (JSON), toutes vraies par défaut. Seul
  `false` masque un élément ; une donnée absente ou illisible ne retire rien de
  l'écran.
- `gf_ui` en est le seul propriétaire : exports `GetPrefs` et `SetPref`,
  événement local `gf_ui:prefsChanged`. Une clé inconnue ou une valeur non
  booléenne est refusée.
- Le serveur ne connaît que la préférence `killcam` coupée, envoyée par
  `gf_killcam:preference`. Il n'en garde qu'une note par joueur, effacée à la
  déconnexion. Aucune table n'est créée.
- Le panneau Paramètres du lobby n'envoie rien au serveur. Les touches restent
  gérées par FiveM ; le lobby les affiche en lecture seule.

## Conséquences

- `gf_ui` gagne le module pur `prefs.lua`, les exports ci-dessus, et le message
  `prefs` à sa page, qui pose les classes `sans-marqueur` et `sans-killfeed` sur
  `<body>`.
- Une victime qui a coupé sa killcam ne reçoit plus d'écran d'attente ni de clip
  relayé, et sa réapparition n'attend pas le clip. Le clip reste demandé au tueur
  et gardé pour les administrateurs.
- La vidéo de killcam redessine le HUD standard : elle ignore les préférences du
  tueur (chantier C38). Limite acceptée.
- Un réglage reste sur le poste : un joueur qui change d'ordinateur retrouve les
  valeurs par défaut.
- Le volume de la musique du lobby reste dans le stockage local de la page NUI.
  Ce n'est pas une préférence de `gf_ui`, et cette décision ne le change pas.
- `gf_lobby` dépend de `gf_ui` et de `gf_menu` en option (`GetResourceState`) :
  si l'un est arrêté, le panneau répond sans préférence, ou avec le bouton du
  viseur inactif, sans erreur.

## Références

- Registre des contrats : [`docs/contrats.md`](../contrats.md) (gf_ui, gf_killcam,
  gf_lobby).
- Comportement côté joueur : [`killcam.md`](../killcam.md),
  [`lobby.md`](../lobby.md) (Paramètres), [`menu-pause.md`](../menu-pause.md)
  (viseur).
- Tests : `tests/lua/ui_prefs_test.lua`, `tests/lua/killcam_preference_test.lua`,
  `tests/lua/lobby_parametres_test.lua`, `tests/lua/menu_viseur_test.lua`,
  `tests/js/lobby_parametres.test.js`.
