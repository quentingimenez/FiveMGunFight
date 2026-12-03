# ADR 0012 — Killcam : vraie vidéo du joueur, HUD et heure compris

- **Statut** : accepté le 2026-12-02 (étapes 1 à 4 ; essais à deux joueurs ouverts)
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

## Étapes 2 à 4 (2026-12-02)

Après l'étape 1, l'utilisateur a tranché le reste. Les points 1 à 3 de la
décision restent valables. Le point 4 ne vaut plus : `Config.Video.Enabled`
passe à `true` avec cette étape.

Décisions de l'utilisateur :

1. **Mémoire vive seulement** : les clips restent en RAM du serveur, jamais
   écrits sur disque ni en base. Ils sont gardés **10 minutes pour les
   admins**, puis effacés.
2. **Rejeu par positions supprimé, sans repli** : `replay.lua`, `record.lua`,
   `track.lua`, les échantillons `gf_killcam:samples`, les clones de peds et la
   caméra scriptée disparaissent. Si la vidéo n'arrive pas, il n'y a pas de
   killcam : la victime réapparaît normalement.
3. **Envoi en morceaux** : le clip va du tueur au serveur, puis à la victime,
   en morceaux de 64 Ki caractères base64, à 256 000 octets/s, relayés dès
   réception. L'envoi d'un bloc de 1,4 Mo à 2 Mio/s avait donné
   `latent event packet overflow` et l'éjection du joueur.
4. **Lecteur WebCodecs sur canvas** : le WebM produit n'a pas d'index `Cues`,
   donc la balise `<video>` ne le lit pas de façon fiable. La page le
   démultiplexe (`demux.js`) et dessine les images décodées sur un canvas
   (`lecteur.js`).
5. **Accès admin** : `/killcams` et le bouton KILLCAMS du panneau F10 ouvrent la
   liste des clips gardés ; un administrateur peut relire un clip.

Conséquences :

- Un clip disparaît après 10 minutes ou au redémarrage du serveur : un admin
  qui arrive plus tard ne le voit plus.
- Pas de killcam si la vidéo échoue : encodeur absent, clip refusé ou trop
  lourd, envoi interrompu, ou délai `Config.Video.WaitMs` dépassé.
- Il n'y a plus qu'une source d'images pour la killcam : le rejeu par positions
  ne reviendra pas comme repli.
- L'étape 5 (essais à deux joueurs) reste ouverte :
  [chantier C25](../chantiers-techniques.md#c25--killcam-refaite-proprement).

## Qualité 720p et visionnage (2026-12-03)

Décisions de l'utilisateur, qui amendent les étapes précédentes :

1. **Qualité 720p à 2 Mbit/s**, au-delà du plafond de 480p : la capture passe
   de 854×480 à 1280×720, à 2 Mbit/s (`Config.Video.Width`, `Height`,
   `Bitrate`). Avant cette décision, la configuration était à 854×480 et
   600 kbit/s.
2. **Visionnage jusqu'à 30 s** : la victime peut regarder son clip 30 secondes
   au plus (`Config.Video.MaxWatchMs`).
3. **La réapparition attend le visionnage** : tant que la victime regarde, sa
   réapparition attend. Elle a lieu dès la fermeture de la lecture (fin du
   clip, Échap, Passer, erreur ou plafond).

Ces décisions remplacent les chiffres d'envoi des étapes 1 à 4 (854×480 à
1 Mbit/s, puis 600 kbit/s ; morceaux de 64 Ki caractères à 256 000 octets/s).
Les autres points des étapes précédentes restent valables : pas de repli,
mémoire vive seulement, lecteur WebCodecs, accès admin.

Mise en œuvre :

- **Clip** : 8 s à 2 Mbit/s, soit environ 2 Mo, ou environ 2,7 millions de
  caractères en base64. Il voyage en 21 morceaux de 128 Ki caractères
  (`PartChars`), à 786 432 octets/s (768 Kio/s) dans les deux sens (`UploadBps`,
  `ForwardBps`) : environ 4,5 s, dans un délai de `WaitMs` de 12 s. Plafond : 48
  morceaux, soit 6 Mi caractères (`MaxParts`, `MaxClipChars`).
  Mesure dans un vrai Chromium, VP8 720p à 2 Mbit/s, scène très agitée : un clip de
  8 s fait 3,09 Mo, soit 4,12 millions de caractères en 32 morceaux, 50 % au-dessus
  du débit visé. À 524 288 o/s, l'envoi prenait 9,5 s, trop juste pour `WaitMs` de
  10 s ; le cas agité part en environ 7 s à 786 432 o/s, dans les 12 s. Pour
  comparaison, `gf_screen` envoie à 1 000 000 o/s en montée et relaie à
  1 500 000 o/s (`Config.UploadBps`, `Config.ForwardBps` de `gf_screen`).
- **Écran d'attente** : dès la mort, la victime reçoit `gf_killcam:pending`. Il
  se ferme à la lecture, à l'abandon (`gf_killcam:videoAbort`), à la
  réapparition réelle (pas un passage en spectateur), ou au plus tard `WaitMs`
  + 3 s.
- **Réapparition** : une réapparition réelle (`gf_core:spawned` sans
  `spectator`) ferme l'écran d'attente et une lecture victime encore ouverte
  (page fermée, focus rendu, `viewing(id, false)`). Un passage en spectateur
  (attaque) ne ferme rien. La réapparition forcée par `gf_redzone`, environ 33 s
  après la mort, borne donc la lecture : la victime ne rejoue jamais sous la
  killcam. La killcam ne gèle pas le corps : c'est `gf_redzone` qui le fait, avant
  de le masquer.
- **Visionnage** : `gf_killcam:viewing(id, true)` toutes les secondes pendant la
  lecture, `false` à la fermeture. Chaque `true` repousse la réapparition de
  2,5 s, sans dépasser 30 s après le premier ; un `true` par 400 ms au plus, les
  autres sont ignorés. Le `false` n'est pas limité.
- **Mémoire** : `MaxStoreChars` passe de 64 Mi à 160 Mi caractères.

Conséquences :

- Le coût d'encodage à 720p et 2 Mbit/s n'est pas mesuré : la mesure Chromium
  ci-dessus donne la taille des clips, pas la charge en jeu. Les chiffres de
  l'étape 1 (854×480 à 1 Mbit/s : 507 → 495 images/s, puis 486 avec envoi
  continu) ne le couvrent pas. L'essai reste à faire à un client, puis à deux
  joueurs ([chantier C25](../chantiers-techniques.md#c25--killcam-refaite-proprement),
  étape 5).
- Le HUD et l'heure sont écrits pour 854×480 et mis à l'échelle par `h / 480` :
  à 1280×720, le facteur vaut 1,5. La mise en page reste proportionnelle ; le
  rendu reste à vérifier en jeu.
- Le trafic par kill passe d'environ 0,6 Mo à environ 2 Mo (3,09 Mo dans le cas
  agité mesuré), par sens, et le
  serveur peut garder jusqu'à 160 Mi caractères en mémoire.
- Une victime qui regarde encore à 33 s (borne de `gf_redzone` : 30 s après
  `RespawnDelay`) réapparaît de force, et sa lecture se ferme avec elle : elle ne
  rejoue jamais sous la killcam. Le cas normal se ferme à la fin du clip.

## HUD identique à celui du jeu (2026-12-03)

Décision de l'utilisateur : le HUD de la killcam doit être le même que celui du
jeu. Il remplace la copie simplifiée de l'étape 1.

- Le HUD reste redessiné sur un canvas. Transformer la page du jeu en image à
  chaque changement (SVG `foreignObject`) est écarté : trop lourd, et le canvas
  risquerait de devenir illisible, ce qui couperait la capture.
- `gf_ui` relaie aussi les photos d'armes (`weapon_photos`, et `photos` dans
  `GetHudState`).
- Les polices sont copiées dans `gf_killcam/html/fonts`.
- Conséquence : un changement visuel de `gf_ui/html` se reporte à la main dans
  `gf_killcam/html/hud_*.js`.

## Limite des événements latents (2026-12-03)

Constat : depuis la PR #205, le tueur est éjecté à chaque kill avec
`latent event packet overflow`. FXServer limite l'envoi latent de chaque joueur à
150 fragments de 2047 octets par seconde (rafale 175). Le clip à 786 432 o/s en
envoie 500 par seconde réelles, à cause de la troncature de la latence
([`pieges-fivem.md`](../pieges-fivem.md) § 12).

Décision :

1. **Limite relevée** dans `server-data/server.cfg` :
   `rateLimiter_latentEventFlood_rate 600` et `_burst 800`. Retour arrière : retirer
   les deux lignes et redémarrer le serveur. Sans elles, la killcam est abandonnée
   (aucune éjection, mais aucune killcam).
2. **Débit décidé par le serveur** : au kill, le serveur calcule le débit du tueur
   à partir de la limite lue (`GFKillcamDebit.sur`, `gf_killcam/debit.lua`), le
   plafonne à `Config.Video.UploadBps` et l'envoie avec la demande de clip. À 600,
   il vaut 682 333 o/s (333 fragments par seconde).
3. **Le client n'envoie jamais plus vite que le débit annoncé.** Sans débit valide,
   il prend le débit de repli de la limite par défaut, 170 583 o/s. Il n'y a pas
   de repli dégradé : un clip qui ne peut pas arriver dans `WaitMs` n'est pas
   envoyé, comme avant.
4. **Amendement** : `UploadBps` n'est plus un débit fixe de 786 432 o/s (section
   « Qualité 720p et visionnage ») mais un plafond, 700 000 o/s. `ForwardBps`, qui
   ne passe pas par ce limiteur, reste à 786 432 o/s.

Conséquences :

- La limite est une convar de FXServer, lue une seule fois, à la création du
  limiteur (premier fragment latent reçu par le serveur) : un changement n'a d'effet
  qu'après redémarrage.
- Elle est partagée par tous les envois latents du joueur vers le serveur.
  `gf_screen` envoie à 500 fragments par seconde : seul, il passe ; pendant une
  killcam, la somme dépasse 600. Le suivi est au chantier
  [C36](../chantiers-techniques.md#c36--débit-latent-de-gf_screen).
- Le réglage n'est pas encore mesuré en jeu à deux joueurs (voir
  [`killcam.md`](../killcam.md), « Débit d'envoi »).

## Références

- [`docs/killcam.md`](../killcam.md) : fonctionnement actuel de la killcam,
  [chantier C25](../chantiers-techniques.md#c25--killcam-refaite-proprement)
