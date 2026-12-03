# Killcam (`gf_killcam`)

La killcam fait revoir à la victime les dernières secondes **de l'écran de son
tueur** : une vraie vidéo, avec le HUD redessiné et l'heure du serveur
incrustés dans l'image. Elle remplace le rejeu par positions, supprimé
(ADR [0012](adr/0012-killcam-video-pov.md), étapes 1 à 4 livrées). Les essais à
deux joueurs restent à faire
([chantier C25](chantiers-techniques.md#c25--killcam-refaite-proprement), étape 5).

En bref :

- chaque joueur des modes listés dans `Config.Modes` garde en continu, en
  mémoire, les 30 dernières secondes de son écran (un anneau), encodées en VP8,
  854×480, 30 images/s, 600 kbit/s ;
- au kill, le tueur n'encode rien : il lit dans son anneau les 8 dernières
  secondes et les envoie au serveur, par morceaux de 64 Ki caractères ;
- le serveur relaie chaque morceau à la victime dès qu'il le reçoit, et garde
  le clip 10 minutes en mémoire pour les administrateurs ;
- **pas de repli** : sans vidéo, il n'y a pas de killcam, et la victime
  réapparaît normalement.

Voir aussi [`architecture.md`](architecture.md) (place de la ressource dans le
dépôt) et [`evenements-serveur.md`](evenements-serveur.md) (surface réseau et
validation des arguments).

## 1. Capture continue chez le tueur

La page NUI de `gf_killcam` (`ui_page 'html/index.html'`) est chargée chez
**chaque** joueur. La capture démarre à l'entrée dans un mode de `Config.Modes`
(joueur vivant, `Config.Video.Enabled` actif) et s'arrête à la mort ou au
changement de mode. Deux règles en découlent :

- l'**anneau** ne se vide pas à l'arrêt : il reste lisible jusqu'au prochain
  démarrage, qui le vide. Un tueur qui meurt dans l'échange d'un kill peut donc
  encore envoyer son clip ;
- la préparation du clip ne lance **aucun `flush()`** de l'encodeur : au moment
  du kill, le jeu du tueur ne fait pas d'encodage supplémentaire. Il lit les
  images déjà encodées. Seul l'arrêt de la capture (mort du joueur lui-même,
  changement de mode) vide l'encodeur avec `flush()`, pour que les dernières
  images, celles du kill, entrent dans l'anneau.

Chaque image suit ce chemin, sans relire les pixels du jeu :

1. `cadence.js` décide si une image est due : échéances fixes à 30 i/s, sans
   dérive, quel que soit le nombre d'images/s du jeu ;
2. `capture.js` rend l'image du jeu (`THREE.CfxTexture`) dans un canvas WebGL
   854×480 jamais affiché, puis la copie dans un canvas 2D ;
3. `incrustation.js` ajoute le HUD (`hud_etat.js`, `hud_dessin.js`) et l'heure
   (`timecode.js`) ; les textes passent par `nettoyage.js` ;
4. `VideoEncoder` (WebCodecs) encode en VP8 à 600 kbit/s, une image clé par
   seconde. Au-delà de 8 images en attente, l'image est sautée : on perd une
   image de vidéo plutôt que de ralentir le jeu.

`ring.js` tient l'anneau de `Config.Video.RingMs` (30 s). Sans WebCodecs, il
n'y a pas de vidéo, donc pas de killcam.

Le clip demandé dure `Config.ReplaySeconds` (8 s). Il se termine à la
**dernière image de l'anneau**, c'est-à-dire à la mort du tueur, et non au
moment où le serveur le demande. `webm.js` l'assemble en un WebM d'un seul
segment, sans index `Cues`, puis le rend en base64.

### HUD dans l'image

FiveM ne capture pas les pages NUI : le HUD est donc **redessiné**.

- `gf_ui` envoie chaque message à sa page, puis le relaie par l'événement
  local `gf_ui:hudMessage`. L'export `gf_ui:GetHudState` donne l'état courant
  au démarrage de la capture.
- `hud_etat.js` garde ce qui est visible à un instant donné (durées
  comprises) ; `hud_dessin.js` le dessine. Le calque n'est redessiné que s'il
  change.
- Sont dessinés : score et chrono, vie, kevlar, objets, armes et munitions,
  kill feed, touches et dégâts, médailles, annonces, notifications,
  classement ouvert. La minicarte, les textes du jeu et le crosshair
  personnalisé sont dessinés par le jeu : ils sont déjà dans l'image.
- Ne sont pas dessinés : le menu Échap, le casier, l'écran de choix des armes,
  l'écran de fin de match.

### Heure dans l'image

En haut à gauche : heure du serveur en UTC, temps depuis le début de la
capture, numéro d'image, nom et numéro du joueur. Le client demande l'heure
par `gf_killcam:heure` au démarrage, puis toutes les `Config.Video.ClockMs`, et
la corrige de la moitié de l'aller-retour. Toutes les vidéos partagent donc la
même horloge, à une seconde près par rapport à l'heure réelle.

## 2. Demande, envoi par morceaux et relais

Sur `gf:playerKilled`, si `Config.Enabled` et `Config.Video.Enabled` sont
actifs, si le mode est dans `Config.Modes`, et si le tueur est connecté et
n'est pas la victime, le serveur :

1. crée un **ticket** (identifiant de 48 caractères au plus) et demande le clip
   au tueur par `gf_killcam:clipRequest` ;
2. réserve à la victime `Config.Video.WaitMs` (7 s) pour recevoir le clip
   entier, depuis le kill : sa réapparition est repoussée d'autant
   (`RemainingMs`).

Le tueur répond par sa page NUI, avec un segment base64 ou un refus. Si le clip
est là et tient en 32 morceaux au plus, le client le découpe en morceaux de
`Config.Video.PartChars` (64 Ki caractères) et les envoie **un par un** :

```
TriggerLatentServerEvent('gf_killcam:clipPart', UploadBps, ticket, index, total, morceau)
```

Entre deux morceaux, le client attend la durée de transfert du précédent, plus
50 ms de marge. Sinon, il envoie `gf_killcam:clipFailed`.

Le serveur contrôle chaque morceau avant de le garder :

- l'émetteur est le tueur du ticket ; `index` et `total` sont des entiers, et
  `total` reste le même pour tout le ticket (1 à 32) ;
- le morceau est une chaîne base64 non vide (alphabet base64 seulement), de
  64 Ki caractères au plus ;
- le premier morceau commence par `GkXf` (en-tête EBML du WebM) ;
- un index déjà reçu est ignoré ; le total cumulé ne dépasse pas 2 Mi caractères.

Tout refus abandonne le ticket. Chaque morceau valide est relayé **aussitôt**
à la victime par `gf_killcam:videoPart`, à `Config.Video.ForwardBps`. Le
premier morceau porte les métadonnées du clip : durée, noms et identifiants du
tueur et de la victime, arme, mode, heure du kill (epoch en millisecondes, UTC,
heure du serveur).

Quand le dernier morceau est reçu, le clip est rangé en mémoire (section 4) et
la réapparition de la victime est repoussée de la durée de transfert du dernier
morceau à `ForwardBps`, plus la durée du clip, plus `EndMarginMs` (3 s), plus
200 ms de garde. La victime garde ainsi le focus pendant la lecture.

Le ticket est **abandonné** si le tueur envoie `clipFailed`, si un morceau est
refusé, si le clip n'est pas complet dans `WaitMs`, ou si le tueur se
déconnecte pendant l'envoi. L'abandon supprime le ticket, efface l'attente de la
victime (elle réapparaît normalement) et lui envoie `gf_killcam:videoAbort` si
elle est connectée. Si c'est la victime qui se déconnecte, le ticket va jusqu'au
bout : le clip reste gardé pour les admins, mais plus rien n'est relayé.

Pourquoi des morceaux : un bloc de 1,4 Mo envoyé à 2 Mio/s par événement latent
a donné `latent event packet overflow` et l'éjection du joueur, au kill. Chaque
morceau reste petit et son envoi est espacé.

## 3. Lecture chez la victime

Le client rassemble les morceaux par identifiant de clip, dans n'importe quel
ordre. Un seul clip est en cours à la fois : un nouvel identifiant remplace
l'ancien, et un clip incomplet après 15 s est jeté.

Quand tout est reçu (morceaux et métadonnées), le client ouvre la page avec le
clip, prend le focus NUI (calque `gf_ui`) et lance une minuterie de sécurité de
la durée du clip plus `EndMarginMs` (victime seulement).

La page lit le WebM avec `demux.js` et décode les images avec WebCodecs
(`lecteur.js`), qu'elle dessine sur un canvas. Il n'y a pas de balise
`<video>` : `webm.js` n'écrit pas d'index `Cues`, et un WebM de ce type ne se
navigue pas de façon fiable dans une balise. Le positionnement se fait donc dans
le lecteur, image par image.

Commandes du lecteur, identiques pour la victime et l'administrateur :

| Action | Bouton | Clavier |
|---|---|---|
| Lecture ou pause | Lecture | Espace |
| Deux secondes en arrière ou en avant | -2 s, +2 s | ← ou → |
| Image précédente ou suivante | Image -, Image + | `,` ou `.` |
| Vitesse | 0,25, 0,5 ou 1 | aucune |
| Position | barre de progression, par glissement | aucune |
| Passer (victime) ou Liste (admin) | Passer, Liste | Échap |

À la fin du clip, la page envoie `killcamEnded` pour la victime, qui voit alors
la page se fermer ; l'administrateur reste sur la dernière image. Sur **Échap**
ou le bouton **Passer**, la victime envoie `killcamSkip`. Dans les deux cas, le
client ferme la page, retire le calque et rend le focus. Une erreur de lecture
envoie `killcamError` et suit le même chemin. La minuterie de sécurité fait de
même si la page ne rend pas la main.

`gf_redzone` relit `exports.gf_killcam:RemainingMs` toutes les 100 ms après
`RespawnDelay`, jusqu'à zéro (30 s au plus), au lieu d'armer un seul délai : un
clip reçu en retard prolonge l'attente, et la victime ne réapparaît pas sous la
lecture.

## 4. Mémoire serveur et accès administrateur

### Mémoire

- Les clips ne sont gardés qu'en **mémoire vive** du serveur : jamais écrits sur
  disque, jamais en base.
- Chaque clip reste **10 minutes** (`Config.Video.KeepMs`), puis il est effacé.
  Au plus 100 clips (`MaxClips`) et 64 Mi caractères (`MaxStoreChars`) sont
  gardés : au-delà, le plus ancien part en premier.
- Un redémarrage du serveur efface tout.

### Liste admin

- Un administrateur tape `/killcams`, ou clique sur **KILLCAMS** dans l'onglet
  OUTILS du panneau F10 : le panneau se ferme alors pour laisser voir la liste.
  Le client envoie `gf_killcam:adminList`.
- Le serveur vérifie `exports.gf_core:IsAdmin(src)` (sous `pcall`) et répond
  au plus une fois par seconde et par joueur. Un non-administrateur ne reçoit
  ni liste, ni message.
- La liste va du plus récent au plus ancien : heure du kill, noms et
  identifiants en jeu du tueur et de la victime, arme, mode, durée, taille. Elle
  ne contient aucun identifiant de compte (licence, IP, Discord).

### Relecture admin

- Un clic sur une ligne de la liste (ou Entrée, la ligne ayant le focus) envoie
  `gf_killcam:adminWatch` avec l'identifiant du clip. Le serveur vérifie
  l'administrateur et l'identifiant, et n'envoie qu'un clip à la fois par
  administrateur.
- Les morceaux arrivent par `gf_killcam:videoPart`, le premier avec
  `meta.admin = true`, espacés au débit `Config.Video.ForwardBps`.
- À la fin, la dernière image reste affichée : pas de fermeture automatique.
  **Échap** ou le bouton **Liste** revient à la liste ; **Échap** sur la liste
  ou le bouton **Fermer** ferme le panneau (`killcamAdminClose`).

## Réglages

Partagés client et serveur, dans `config.lua`.

| Réglage | Valeur | Effet |
|---|---|---|
| `Config.Enabled` | `true` | Active la ressource ; à `false`, ni capture ni killcam |
| `Config.ReplaySeconds` | `8` | Durée du clip demandé au tueur, bornée côté serveur à 3..12 secondes |
| `Config.Modes` | `{ attack = true, redzone = true }` | Modes où la killcam est active |

`Config.Video` :

| Réglage | Valeur | Effet |
|---|---|---|
| `Enabled` | `true` | Capture, envoi et lecture. À `false`, aucune killcam (pas de repli) |
| `Width` × `Height` | `854` × `480` | Résolution de capture |
| `Fps` | `30` | Images par seconde encodées |
| `Bitrate` | `600000` | Débit visé de l'encodeur, en bit/s (environ 600 Ko pour 8 s) |
| `RingMs` | `30000` | Durée gardée en anneau chez chaque joueur |
| `ClockMs` | `60000` | Intervalle entre deux demandes de l'heure du serveur |
| `PartChars` | `65536` | Taille maximale d'un morceau, en caractères base64 (64 Ki) |
| `MaxParts` | `32` | Nombre maximal de morceaux par clip |
| `MaxClipChars` | `2 * 1024 * 1024` | Taille maximale d'un clip, en caractères base64 (2 Mi) |
| `UploadBps` | `256000` | Débit d'envoi tueur vers serveur, en **octets** par seconde |
| `ForwardBps` | `256000` | Débit de relais serveur vers victime ou admin, en octets par seconde |
| `WaitMs` | `7000` | Délai maximal pour recevoir tout le clip du tueur, depuis le kill |
| `EndMarginMs` | `3000` | Focus gardé après la fin annoncée du clip |
| `KeepMs` | `600000` | Conservation en mémoire, pour les admins (10 minutes) |
| `MaxClips` | `100` | Nombre de clips gardés ; au-delà, le plus ancien est effacé |
| `MaxStoreChars` | `64 * 1024 * 1024` | Plafond mémoire total (caractères) ; le plus ancien est effacé d'abord |

Réglages supprimés avec le rejeu par positions : `BufferSeconds`, `SampleMs`,
`BatchMs`, `MaxOthers`, `OthersRadius`, `Video.Bps` (remplacé par `UploadBps`
et `ForwardBps`) et `Video.MarginMs`.

## Événements

Les événements client vers serveur sont listés dans
[`evenements-serveur.md`](evenements-serveur.md), avec leur validation et leur
rate-limit. Ceux de la killcam :

| Événement | Sens | Rôle |
|---|---|---|
| `gf:playerKilled` | écouté | ouvre le ticket et repousse la réapparition de la victime |
| `gf_ui:hudMessage` | écouté | message de HUD, redessiné dans l'image |
| `playerDropped` | écouté | abandon du ticket si le tueur part pendant l'envoi ; rien n'est relayé si la victime part |
| `gf_killcam:clipRequest` | serveur vers tueur | demande le clip (ticket, durée) |
| `gf_killcam:clipPart` | tueur vers serveur, latent | un morceau du clip |
| `gf_killcam:clipFailed` | tueur vers serveur | pas de clip : abandon |
| `gf_killcam:videoPart` | serveur vers victime ou admin, latent | un morceau relayé ; métadonnées au premier |
| `gf_killcam:videoAbort` | serveur vers victime | le clip est abandonné |
| `gf_killcam:heure` | client vers serveur, puis serveur vers client | heure du serveur (aller-retour) |
| `gf_killcam:adminList` | client vers serveur, puis serveur vers admin | liste des clips gardés |
| `gf_killcam:adminWatch` | client vers serveur | relecture d'un clip gardé |

Export : `RemainingMs(victime)` donne le temps restant avant la réapparition ;
`gf_redzone` le lit.

Supprimés : `gf_killcam:samples`, `gf_killcam:play`, `gf_killcam:clip` et
`gf_killcam:playVideo`. `gf_killcam` n'écoute plus `gf:modeLeft`, puisqu'il ne
garde plus de tampon de positions.

## Limites explicites

- **Pas de repli.** Sans clip vidéo complet à temps (encodeur indisponible,
  envoi refusé ou interrompu, `WaitMs` dépassé, page en erreur), il n'y a pas
  de killcam. La victime réapparaît normalement.
- **Clip perdu** au redémarrage du serveur, après 10 minutes, ou quand la mémoire
  est pleine (`MaxClips`, `MaxStoreChars`). La victime ne le revoit pas si elle
  se déconnecte avant la lecture.
- **Le HUD de la vidéo est redessiné**, plus simple que l'original ; les pages
  ouvertes par-dessus le jeu n'y sont pas. Le son n'est pas enregistré.
- **Une triche affichée hors de l'image du jeu est invisible**, et un tricheur
  peut modifier sa propre capture : un clip est un indice, pas une preuve.
- **Coût d'encodage** : l'encodeur tourne pendant toute la vie de chaque joueur
  dans un mode listé, à 600 kbit/s (environ 75 Ko/s de sortie, gardée en anneau,
  jamais envoyée au fil de l'eau). Mesuré à l'essai de l'étape 1 (un client,
  sans adversaire, ADR 0012) : 30,00 images/s tenues, environ −2 % d'images/s
  avec la capture, environ −4 % avec envoi continu. Pas encore mesuré à deux
  joueurs.
- **Coût réseau au kill** : environ 600 Ko de vidéo par kill et par sens, soit
  environ 800 Ko en base64. Le clip voyage une fois du tueur au serveur, puis
  une fois du serveur à la victime, en environ 13 morceaux : environ 4 s à
  256 000 o/s, dans les 7 s de `WaitMs`. Un admin qui relit un clip le
  télécharge à son tour.
- **Risque de rendu** : des joueurs signalent une image noire avec le rendu
  Enhanced et DLSS (discussion citizenfx/rfc #156). Non vérifié sur ce
  serveur : à tester en jeu avant de compter sur la vidéo.
- **Essais à deux joueurs non faits.** Le plantage signalé en attaque de zone,
  au moment du kill, n'est pas revérifié. Les essais à faire sont le chantier
  C25, étape 5 : deux joueurs s'entretuent en attaque et en redzone, sans
  plantage chez le tueur ni chez la victime.
- Seuls les modes listés dans `Config.Modes` sont couverts. Pas de killcam si le
  tueur est absent (suicide, déconnexion), si son anneau est vide, ou si
  `Config.Enabled` est à `false`.

## Dépannage rapide

- Aucune killcam : vérifier `Config.Enabled`, `Config.Video.Enabled`, le mode
  dans `Config.Modes`, et que le tueur était connecté.
- La victime réapparaît sans vidéo : le tueur n'a pas envoyé le clip à temps
  (`clipFailed`, `WaitMs`). Lire le journal client du tueur avec
  `scripts/journal_client.py`.
- Clip reçu en retard ou jamais : vérifier `Config.Video.WaitMs` et
  `UploadBps`. Un seul morceau refusé abandonne tout le clip.
- Liste admin vide : clip plus vieux que `KeepMs` (10 minutes), ou redémarrage
  du serveur.
- Les événements sont documentés dans
  [`evenements-serveur.md`](evenements-serveur.md), la place de la ressource
  dans [`architecture.md`](architecture.md), la décision dans
  [l'ADR 0012](adr/0012-killcam-video-pov.md).
