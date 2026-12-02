# ADR 0012 — Killcam : vraie vidéo du joueur, HUD et heure compris

- **Statut** : accepté pour la capture (étape 1) ; le reste est proposé
- **Date** : 2026-12-02
- **Décideurs** : Warden696
- **Remplace** : [0006](0006-killcam-video.md)

## Contexte

Demande de l'utilisateur : la killcam doit être une vraie vidéo de l'écran du
joueur, à 30 images/s et 480p au plus, avec le HUD et l'heure visibles, pour
que les admins puissent repérer une triche. Le rejeu par positions est rejeté.

Un essai isolé du 2 décembre 2026, sur un client réel, a donné ces faits :

| Constat | Mesure |
|---|---|
| WebCodecs marche dans FiveM | Chromium 144, VP8 accepté |
| 30 images/s tenues | 30,00 sur 8 min 45 sans pause, 0 image perdue |
| Coût de la capture | 507 → 495 images/s en jeu (environ −2 %) |
| Coût avec envoi continu | 486 images/s (environ −4 %) |
| Rendu direct ou relecture des pixels | 0,15 ms contre 2 ms par image |
| HUD NUI | absent de l'image : un carré affiché par une page n'est pas capturé |
| HUD du jeu, minicarte | présents dans l'image |
| Clip envoyé à 2 Mio/s | joueur éjecté : `latent event packet overflow` |

Le PC de l'essai est très puissant, et l'essai s'est fait sans adversaire.

## Décision

1. **Capture** : l'image du jeu est rendue directement (sans relire les
   pixels) et encodée en VP8, 854×480, 30 images/s, 1 Mbit/s. Le repli
   `MediaRecorder` est retiré.
2. **HUD** : `gf_killcam` le redessine dans l'image. `gf_ui` lui passe chaque
   message affiché au joueur (`gf_ui:hudMessage`) et l'état courant
   (`GetHudState`). Les deux voient donc la même donnée.
3. **Heure** : l'image porte l'heure du serveur en UTC, le temps depuis le
   début de la capture, le numéro d'image, le nom et le numéro du joueur.
4. **Rien n'est actif en production à cette étape** :
   `Config.Video.Enabled` reste à `false`.

Les étapes suivantes (envoi par morceaux, stockage, lecteur, accès admin,
retrait du rejeu de positions) auront chacune leur accord.

## Conséquences

- Le HUD de la vidéo est une **copie redessinée**, plus simple que celui du
  joueur. Les menus et pages ouvertes par-dessus le jeu n'y sont pas.
- Une triche affichée hors de l'image du jeu reste invisible, et un tricheur
  peut modifier sa propre capture : un clip est un indice, pas une preuve.
- L'ancien envoi du clip (2 Mio/s, au moment du kill) ne doit pas être
  réactivé : il peut éjecter le joueur.
- Une nouvelle information du HUD passe par `gf_ui` **et** par
  `html/hud_etat.js` et `html/hud_dessin.js`, sinon elle manque à la vidéo.

## Références

- [`docs/killcam.md`](../killcam.md),
  [chantier C25](../chantiers-techniques.md#c25--killcam-refaite-proprement)
