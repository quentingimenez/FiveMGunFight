# ADR 0006 — Killcam vidéo côté tueur

- **Statut** : remplacé par [0012](0012-killcam-video-pov.md)
- **Date** : 2026-11-30
- **Décideurs** : WardenPro

## Contexte

La killcam livrée aujourd'hui est une **restitution de données**. `record.lua`
échantillonne toutes les 100 ms la position, le cap, la caméra, l'arme et la
visée de chaque joueur ; à la mort, le serveur assemble ces échantillons en un
clip de 8 s qu'il envoie à la victime, qui rejoue le tout avec des clones de
peds. `docs/killcam.md` le dit explicitement : ni capture d'écran, ni flux
vidéo, aucun tir rejoué.

La demande est autre : la victime doit revoir **les 30 dernières secondes de
l'écran du tueur**, en vidéo, avec au moins 480p de résolution, à la demande,
sans conservation.

Trois contraintes cadrent la solution. Aucune API vidéo n'existe côté serveur
FiveM : la capture ne peut être que côté client. Le rendu du jeu n'est lisible
que dans une page NUI, par `THREE.CfxTexture` — le chemin déjà employé par
`gf_screen`, qui capture en 1280×720 et documente qu'au-delà de 15 i/s à cette
taille « l'encodage dans la page dépasse le temps d'une image et le jeu du
joueur ralentit ». Enfin, les natives Rockstar Editor
(`_START_RECORDING` `0xC3AC2FFF9612AC81`, `_STOP_RECORDING_AND_SAVE_CLIP`
`0x071A5197D6AFC8B3`, `_SAVE_RECORDING_CLIP` `0x644546EC5287471B`) produisent un
`.clip` que **rien** n'expose aux scripts : ni chemin, ni lecture, ni envoi ;
seule l'interface de l'éditeur l'ouvre, dans la session, et les sauvegardes
échouent régulièrement.

## Options

1. **Statu quo** : garder le rejeu de données. Coût nul, déjà livré, mais ne
   répond ni à la durée (30 s), ni à la nature (vidéo) de la demande.
2. **Rockstar Editor** : qualité native et vrai tampon de 30 s, mais fichier
   `.clip` inexploitable par un script, aucune native de chemin ou de lecture,
   export manuel par l'éditeur. Écarté.
3. **`MediaRecorder` en continu, puis découpe du WebM** : prouvé en FiveM
   (Straye Capture, Turbo Smart Glasses) et simple à démarrer, mais aucun
   contrôle des keyframes ; couper un flux continu au cluster donne des
   horodatages non nuls et une première image qui n'est pas toujours une
   keyframe, donc un début de lecture qui saute ou se fige.
4. **WebCodecs `VideoEncoder` + muxeur WebM maison** : contrôle exact des
   keyframes et de la fenêtre demandée, 480p à 24 i/s. Risque : WebCodecs peut
   manquer dans le CEF de FiveM ; il faut alors un repli.

## Décision

**Option 4 en principal, option 3 en repli automatique**, sous une seule
interface : la page capture remet à Lua une liste de segments WebM en base64.

Règles d'application :

- capture **côté tueur** uniquement, dans une page NUI de `gf_killcam` ;
- 854×480, 24 i/s, 1,5 Mbit/s, keyframe toutes les secondes, anneau de 30 s ;
- à la mort, le serveur demande un clip au tueur, l'attend
  `Config.Video.WaitMs` (2,5 s) puis relaie au plus 4 segments à la **victime
  seule**, en latent à 2 Mo/s, sans jamais l'écrire sur disque ni en base ;
- un ticket par mort, consommé une fois ; clip refusé si le ticket est inconnu,
  s'il vient d'un autre joueur, s'il dépasse 4 Mio de base64, si un segment
  dépasse 4 Mio ou s'il ne commence pas par l'ID EBML `1A 45 DF A3` (soit
  `GkXf` en base64 — les octets suivants, taille du segment, varient) ;
- repli automatique sur le rejeu de données actuel si la vidéo n'arrive pas à
  temps, si WebCodecs et `MediaRecorder` manquent, ou si le tueur est absent ;
  un tueur qui se déconnecte pendant l'attente déclenche le repli tout de suite ;
- `gf_redzone` relit `RemainingMs` toutes les 100 ms au lieu d'armer un seul
  délai : `RemainingMs` inclut la marge de transfert puis, au succès, la durée
  du clip plus `Config.Video.EndMarginMs` (3 s) pendant lesquels la page tient
  encore le focus ; la réapparition attend la fin réelle de la lecture même si
  le clip est accepté après la première lecture.

## Conséquences

- `gf_killcam` gagne une `ui_page` et un fichier client de capture ; le serveur
  ne stocke rien et le tampon de données de 30 s reste la source du repli.
- Coût réseau : environ 2 Mio de base64 par mort dans chaque sens, contre 250 Kio
  pour le clip de données ; la réapparition est retardée d'environ 2,5 s de plus
  qu'aujourd'hui.
- Le repli `MediaRecorder` produit des segments autonomes de 4 s : la lecture
  est une playlist, avec une couture visible toutes les 4 s. C'est dégradé, pas
  acceptable comme régime normal : la qualité principale dépend de WebCodecs
  dans le CEF de FiveM, à vérifier en jeu.
- Le tueur paie le coût CPU de l'encodage pendant la partie ; la capture
  s'arrête à sa mort mais l'anneau est conservé pour répondre à la demande.
- La vidéo montre l'écran du tueur (HUD du jeu compris, NUI des autres
  ressources exclue) et n'est envoyée qu'à la victime, en mémoire.

## Références

- [`docs/killcam.md`](../killcam.md) — fonctionnement actuel de la killcam. Le
  rejeu de données décrit par cet ADR a été retiré (voir
  [ADR 0012](0012-killcam-video-pov.md)).
- `server-data/resources/[gunfight]/gf_screen/html/app.js` — chemin
  `CfxTexture` → `readRenderTargetPixels` déjà validé en jeu.
- [`docs/panneau-admin.md`](../panneau-admin.md) — limites de la capture
  d'images en NUI.
