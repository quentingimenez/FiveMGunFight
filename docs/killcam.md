# Killcam (`gf_killcam`)

La killcam fait revoir à la victime les dernières secondes **du point de vue de
son tueur**. La vidéo est refaite par étapes
(ADR [0012](adr/0012-killcam-video-pov.md)) ; elle reste coupée en production
(`Config.Video.Enabled = false`). Deux chemins existent :

| Chemin | Source des images | Quand il sert |
|---|---|---|
| **Vidéo** (coupée) | la page NUI du tueur encode son écran de jeu, avec le HUD et l'heure | clip reçu avant `Config.Video.WaitMs` |
| **Données** (repli) | échantillons de positions reconstruits par `replay.lua` | clip absent, en retard, invalide, ou `Config.Video.Enabled = false` |

Dans les deux cas, le clip part uniquement vers la **victime** et n'est jamais
conservé par le serveur.

Voir aussi [`architecture.md`](architecture.md) (place de la ressource dans le
dépôt) et [`evenements-serveur.md`](evenements-serveur.md) (surface réseau et
validation des arguments).

## 1. Capture vidéo côté tueur

La page NUI de `gf_killcam` (`ui_page 'html/index.html'`) est chargée sur le
client de **chaque** joueur. Pendant une partie, `capture.lua` la démarre dès
que `GFKillcamRecord.peutEnregistrer()` est vrai (mode dans `Config.Modes`,
ped vivant) et que `Config.Video.Enabled` est actif ; elle s'arrête sur mort,
changement de mode ou désactivation.

Chaque image suit ce chemin, sans relire les pixels du jeu :

1. `cadence.js` décide si une image est due : échéances fixes à 30 i/s, sans
   dérive, quel que soit le nombre d'images/s du jeu ;
2. `capture.js` rend l'image du jeu (`THREE.CfxTexture`) dans un canvas WebGL
   854×480 jamais affiché, puis la copie dans un canvas 2D ;
3. `incrustation.js` ajoute le HUD (`hud_etat.js`, `hud_dessin.js`) et l'heure
   (`timecode.js`) ; les textes passent par `nettoyage.js` ;
4. `VideoEncoder` (WebCodecs) encode en VP8, 1 Mbit/s, une keyframe par
   seconde. Au-delà de 8 images en attente, l'image est sautée : on perd une
   image de vidéo plutôt que de ralentir le jeu.

L'anneau garde les 30 dernières secondes. Sans WebCodecs, il n'y a pas de
vidéo.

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
capture, numéro d’image, nom et numéro du joueur. Le client demande l'heure
par `gf_killcam:heure` au démarrage, puis toutes les `Config.Video.ClockMs`, et
la corrige de la moitié de l'aller-retour. Toutes les vidéos partagent donc la
même horloge, juste à une seconde près par rapport à l'heure réelle.

À la demande de clip, `webm.js` assemble les chunks retenus en un WebM
complet (EBML, piste `V_VP8`, `Duration`) et le rend en base64. Le clip tient
en **un seul** segment (jusqu'à 12 s). L'anneau reste en mémoire du client :
rien n'est écrit sur disque.

## 2. Demande, validation et transfert

Sur `gf:playerKilled`, le serveur :

1. assemble comme avant le clip de données (repli) et pose l'attente de
   réapparition de la victime (`RemainingMs`) avec la marge de transfert ;
2. crée un **ticket court et unique** (`k<n>-<hex>`) valable
   `Config.Video.WaitMs` (2,5 s) et l'envoie au **tueur** avec
   `TriggerClientEvent('gf_killcam:clipRequest', tueur, ticket, dureeMs)` ;
3. reçoit le clip par `TriggerLatentServerEvent('gf_killcam:clip', 2 Mio/s,
   ticket, segments)` et le valide :
   - source = tueur attendu pour ce ticket, ticket non expiré, victime encore
     connectée ;
   - 1 à 4 segments base64, chacun commençant par l'ID EBML `1A 45 DF A3`
     (`GkXf` en base64 ; les octets suivants, taille du segment, varient) et
     plafonné à `Config.Video.MaxClipChars` (4 Mio) ; la somme des segments
     est comparée au même plafond, et un VP8 au-dessus du débit visé garde
     ainsi sa marge (12 s à 1,5 Mbit/s font 3 M de caractères) ;
   - un seul clip par ticket.

   Un clip refusé laisse l'attente en place : le repli par timeout s'applique.
   L'événement n'a pas de rate-limit propre : le ticket est validé et consommé
   avant tout travail, donc un client ne peut ni rejouer ni amplifier un envoi.
4. en cas de succès, relaie le clip à la victime avec
   `TriggerLatentClientEvent('gf_killcam:playVideo', victime, Config.Video.Bps,
   segments, dureeMs, nomDuTueur)` et pose `RemainingMs` à la durée du clip
   plus `Config.Video.EndMarginMs` (3 s), plus le transfert estimé, plus 200 ms
   de garde : la page de lecture ne reçoit le clip qu'une fois le transfert
   latent terminé et garde ensuite le focus pendant `EndMarginMs` après
   réception. Sans ce calcul, la victime réapparaîtrait sous la page ouverte si
   son délai de sécurité se déclenchait avant que la page ne rende la main. Le
   transfert est estimé par `ceil(caractères base64 × 1000 / Config.Video.Bps)`
   millisecondes.

Sans clip dans `Config.Video.WaitMs`, le serveur envoie le rejeu de données
(`gf_killcam:play`) et ne laisse à la victime que `duree + 300 ms` d'attente.
Quand `Config.Video.Enabled = false`, le rejeu de données part immédiatement,
sans marge.

Le clip ne fait que **transiter** par le serveur : il est relayé puis oublié,
sans écriture disque ni table.

## 3. Lecture chez la victime

`gf_killcam:playVideo` ferme d'abord le rejeu de données encore ouvert, empile
le calque NUI `gf_killcam` (comme les menus du dépôt), prend le focus avec le
curseur (le bouton **Passer** doit être cliquable) et passe les segments à la
page, qui les relit dans une balise `<video>` (WebM, muet). `Échap` ou le
bouton **Passer** ferment la page, retirent le calque et rendent le focus ; une
erreur de lecture produit `killcamError` et suit le même chemin. Un délai de
sécurité de 3 s après la durée annoncée ferme la page et rend le focus si elle
ne rend jamais la main.

`gf_redzone` relit `exports.gf_killcam:RemainingMs` toutes les 100 ms après
`RespawnDelay` au lieu d'armer un seul délai : un clip vidéo reçu en retard
prolonge l'attente, et la victime ne réapparaît plus sous la lecture.

## 4. Rejeu de données (repli)

`record.lua` échantillonne le jeu toutes les `Config.SampleMs` (100 ms) :
position et cap du ped, caméra de jeu, arme, visée, tir, véhicule. Les lots
(1 à 15 échantillons) partent toutes les `Config.BatchMs` par
`TriggerServerEvent('gf_killcam:samples', lot)`, avec un rate-limit serveur
d'un lot par 700 ms et par joueur et un tampon de `Config.BufferSeconds`.

Sur mort, le serveur assemble un clip de données
`{ killer, victim, others, weapon, duration }` (au plus `Config.MaxOthers`
joueurs dans `Config.OthersRadius`) et le rejoue chez la victime avec
`replay.lua` : interpolation des positions, caps et caméra entre échantillons.
Ce rejeu ne rejoue **aucun tir ni effet**, seulement des trajectoires.

Chaque acteur est rejoué par une copie locale de son ped (`ClonePed`), sauf un
joueur distant mort : en échange de kills, le tueur meurt aussi et son ped est
en animation de mort ou recréé par sa réapparition. Le cloner à ce moment est
la piste retenue pour le plantage de la victime signalé en échange de kills
(`GTA5_b3889.exe+16E6147`), à confirmer à deux joueurs. Il est alors rejoué
avec le modèle de base (`GFKillcamTrack.peutCloner`).

## Réglages

Partagés client/serveur dans `config.lua`.

| Réglage | Valeur | Effet |
|---|---|---|
| `Config.Enabled` | `true` | Active la ressource ; à `false`, plus aucun enregistrement |
| `Config.BufferSeconds` | `30` | Durée du tampon d'échantillons de données |
| `Config.ReplaySeconds` | `8` | Durée demandée, bornée à 3..12 secondes |
| `Config.SampleMs` | `100` | Intervalle entre deux échantillons |
| `Config.BatchMs` | `1000` | Intervalle entre deux lots `gf_killcam:samples` |
| `Config.MaxOthers` | `6` | Joueurs supplémentaires dans le clip de données |
| `Config.OthersRadius` | `120.0` | Rayon (mètres) des `others` |
| `Config.Modes` | `{ attack = true, redzone = true }` | Modes où la killcam est active |

`Config.Video` :

| Réglage | Valeur | Effet |
|---|---|---|
| `Enabled` | `false` | Capture et lecture vidéo ; à `false`, rejeu de données seul. Coupée : voir Limites |
| `Width` × `Height` | `854` × `480` | Résolution de capture (480p minimum) |
| `Fps` | `30` | Images par seconde encodées |
| `Bitrate` | `1000000` | Débit visé de l'encodeur (bit/s) |
| `RingMs` | `30000` | Anneau des dernières secondes conservé par la page |
| `ClockMs` | `60000` | Intervalle entre deux demandes de l'heure du serveur |
| `WaitMs` | `2500` | Délai laissé au tueur pour rendre son clip |
| `MarginMs` | `2500` | Marge de réapparition couvrant le transfert |
| `EndMarginMs` | `3000` | Temps de focus gardé après la fin du clip, avant réapparition ; partagé entre `server.lua` et `capture.lua` (`MARGE_FIN_MS`) |
| `MaxClipChars` | `4 * 1024 * 1024` | Plafond du clip en base64, appliqué à chaque segment comme à leur somme |
| `Bps` | `2 * 1024 * 1024` | Débit des transferts latents du clip, en **octets** par seconde (comme `gf_screen`) ; sert aussi à estimer le temps de transfert de l'attente de réapparition |

Coût réseau des échantillons de données : environ 1,5 à 2,5 Ko/s par joueur
(15 nombres JSON à 10 échantillons/s). Le clip vidéo n'est transféré qu'à la
mort, dans les deux sens.

## Limites explicites

- **Vidéo coupée par défaut** (`Config.Video.Enabled = false`) : en attaque de
  zone, le jeu du tueur plantait au moment du kill, quand le serveur lui demande
  d'encoder le clip. Signalé par les joueurs le 30/11/2026, sans rapport de
  plantage exploitable. Le rejeu de données est utilisé seul, le temps
  que la killcam soit refaite
  ([chantier C25](chantiers-techniques.md#c25--killcam-refaite-proprement)).
- **L'ancien envoi peut éjecter le joueur** : le 2 décembre 2026, un clip
  envoyé à 2 Mio/s par événement latent a donné `latent event packet overflow`
  et la déconnexion du client. Piste sérieuse, non prouvée, pour le plantage
  ci-dessus. Ne pas réactiver la vidéo avant le nouvel envoi (étape 2).

- Le HUD de la vidéo est **redessiné**, plus simple que l'original ; les pages
  ouvertes par-dessus le jeu n'y sont pas. Le son n'est pas enregistré.
- Une triche affichée hors de l'image du jeu est invisible, et un tricheur
  peut modifier sa propre capture : un clip est un indice, pas une preuve.
- Résolution et débit sont fixes (854×480, 30 i/s, 1 Mbit/s) : environ 1 Mo
  pour 8 secondes, soit environ 1,4 Mo en base64.
- Le clip n'est **jamais conservé** : ni sur disque, ni en base, ni en
  historique ; il est perdu si la victime se déconnecte avant la lecture.
- Si l'encodeur ne suit pas, des images sont sautées (pas de ralentissement du
  jeu au-delà de la limite de file).
- Repli automatique sur le rejeu de données si WebCodecs est indisponible, si
  le clip dépasse `WaitMs`, est invalide ou trop lourd.
- **Pas de killcam** si le tueur est absent (suicide, déconnexion), si son
  tampon est vide, ou si `Config.Enabled` est à `false`. Un tueur qui se
  déconnecte pendant l'attente déclenche tout de suite le repli de données.
- Seuls les modes listés dans `Config.Modes` sont couverts.

## Dépannage rapide

- Aucune killcam : vérifier `Config.Enabled = true` et le mode dans
  `Config.Modes`.
- Killcam de données au lieu de la vidéo : lire le journal client
  (`[gf_killcam] capture : …`, `killcamError`) et vérifier `Config.Video.Enabled`,
  puis `Config.Video.WaitMs`.
- Clip absent du client : vérifier que `gf_killcam` est démarrée juste après
  `gf_core` dans `server.cfg`.
- Rejeu de données saccadé ou court : `Config.SampleMs`, `Config.BatchMs`,
  `Config.ReplaySeconds` (3..12 s), et le rate-limit de 700 ms par joueur.
- Les événements sont documentés dans
  [`evenements-serveur.md`](evenements-serveur.md), la place de la ressource
  dans [`architecture.md`](architecture.md), la décision dans
  [`adr/0006-killcam-video.md`](adr/0006-killcam-video.md).
