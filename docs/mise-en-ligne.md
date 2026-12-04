# Mettre le serveur en ligne et l'exploiter

Déployer sur un VPS l'image publiée par la CI, la mettre à jour, revenir en
arrière, sauvegarder et restaurer. Ce document donne la vue d'ensemble ; les
procédures pas à pas du jour de l'incident sont les
[runbooks](README.md#exploitation).

## Mettre le serveur en ligne (VPS)

La production **ne clone pas le dépôt et ne construit rien** : elle télécharge l'image
publiée sur GitHub Container Registry (GHCR) par la CI. Le dossier de déploiement ne
contient que :

- `docker-compose.yml` et `docker-compose.prod.yml` ;
- `.env.example` (modèle) et `.env` (configuration, dont `IMAGE_REF`) ;
- `docker/` (`mariadb.cnf` et `db/init/`, montés par le socle ; le schéma vient des migrations de `gf_db`, pas de `db/init/`) ;
- `scripts/` (`deployer.sh`, `verifier-sante.sh`, `sauvegarder.sh`,
  `restaurer.sh`) et, pour consultation, `docs/runbooks/`.

`server-data/` n'est **pas** copié : il vient de l'image. Seul le volume des maps est
conservé séparément pour que les maps créées en jeu survivent aux mises à jour.

1. Loue un VPS Linux (Ubuntu/Debian) avec disque NVMe. Ordre de grandeur :
   **4 vCPU / 8 Go** pour une trentaine de joueurs simultanés, **8 vCPU / 16 Go**
   pour viser plusieurs centaines de places.
2. Installe Docker : `curl -fsSL https://get.docker.com | sh`
3. Crée un dossier de déploiement (par exemple `/opt/sol`) et copies-y les fichiers
   listés ci-dessus depuis ton poste (WinSCP, `scp`). Git n'est pas nécessaire sur le VPS.
4. L'image GHCR est **privée** : connecte-toi avec un token GitHub limité à
   `read:packages` (Settings → Developer settings → Personal access tokens).
   ```
   echo "$GHCR_TOKEN" | docker login ghcr.io -u TON_COMPTE --password-stdin
   ```
   Ne mets jamais ce token dans `.env`, dans une commande enregistrée ou dans le dépôt.
5. `cp .env.example .env`, remplis `LICENSE_KEY`, `MAX_PLAYERS` et les mots de passe
   `MARIADB_*`, puis renseigne `IMAGE_REF` avec un **digest** (pas un tag), par exemple :
   ```
   IMAGE_REF=ghcr.io/compte/sol@sha256:0123456789abcdef...
   ```
   Le digest se lit avec `docker buildx imagetools inspect ghcr.io/compte/sol:v1.2.3`
   (ligne `Digest`). Un tag peut être réécrit ; le digest non.
6. Contrôle le plan, puis déploie :
   ```
   bash scripts/deployer.sh --dry-run
   bash scripts/deployer.sh --force
   ```
   Le script tire l'image, attend la santé, vérifie `dynamic.json` et revient au
   digest précédent en cas d'échec. Il ne lit jamais le contenu de `.env`. Pour un
   premier déploiement manuel, les commandes équivalentes restent :
   ```
   docker compose -f docker-compose.yml -f docker-compose.prod.yml pull
   docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d --wait
   docker compose -f docker-compose.yml -f docker-compose.prod.yml ps
   docker compose -f docker-compose.yml -f docker-compose.prod.yml logs -f fxserver
   ```
7. Ouvre seulement les ports **30120 TCP et UDP** dans le pare-feu du VPS : c'est tout
   pour le jeu. txAdmin (40120) n'écoute que sur la boucle locale ; pour y accéder, vois
   le tunnel SSH du [panneau txAdmin](installation.md#panneau-web-txadmin).
8. Les joueurs se connectent avec `connect IP_DU_VPS` (ou via la liste des serveurs FiveM).

Les volumes de production s'appellent **`sol-prod-txdata`** (comptes txAdmin),
**`sol-prod-dbdata`** (base MariaDB), **`sol-prod-maps`** (`maps.json`),
**`sol-prod-characters`** (ancien fichier des personnages, importé en base), **`sol-prod-thumbs`** (photos des menus,
`/thumbs`) et **`sol-prod-vehicles`** (véhicule de base et customs). Ils
sont distincts de ceux du développement (`sol_txdata`, `sol_dbdata`) : lancer
le mauvais fichier Compose ne peut donc pas écrire dans l'autre environnement.

Au premier démarrage, la base est initialisée par MariaDB et Docker recopie le contenu
de l'image dans le volume `maps` neuf. Si le volume existait déjà mais sans `maps.json`
(volume préparé à la main, ancien déploiement), `docker/entrypoint.sh` copie le modèle
fourni par l'image (amorçage automatique, activé par `GF_SEED_MAPS: "true"` dans la
surcouche prod). Les photos et les customs de véhicules sont **complétées** à chaque
démarrage (`GF_SEED_DATA: "true"`) : ce que l'image apporte de nouveau (une photo ajoutée au
dépôt, par exemple) est copié dans le volume, sans jamais écraser ce qui a été fait en jeu.
Ne supprime pas ces volumes : `down -v` efface la base, txAdmin et les
maps. Si tu reprends des données d'un ancien déploiement, copie-les dans les volumes,
conteneurs arrêtés, **avant** le premier démarrage.

**Mise à jour** : quand un tag `v*` est publié, la CI produit l'image et son
digest. Valide-le en préproduction (`docker-compose.staging.yml`), sauvegarde,
puis déploie :

```
IMAGE_REF='ghcr.io/compte/sol@sha256:...' bash scripts/deployer.sh --dry-run
IMAGE_REF='ghcr.io/compte/sol@sha256:...' bash scripts/deployer.sh --force
```

Le script mémorise le digest précédent dans `backups/.image-precedente` et
effectue un rollback automatique si le contrôle de santé échoue. Procédure
complète : [runbooks/mise-a-jour.md](runbooks/mise-a-jour.md).

**Retour arrière** : `bash scripts/deployer.sh --force --rollback`, ou remets
l'ancien digest dans `IMAGE_REF` et relance `--force`. Les volumes ne sont pas
supprimés par un changement d'image. Voir
[runbooks/incident.md](runbooks/incident.md).

Sur **Unraid**, ne monte pas `server-data` complet : cela masquerait les
ressources de l'image et figerait le badge du lobby. Seuls `gf_maps/data`,
`gf_lobby/data` et `txData` doivent persister. Migration et gabarit de conteneur neuf :
[runbooks/deploiement-unraid.md](runbooks/deploiement-unraid.md).

Une installation créée avant le renommage du projet en SOL (volumes
`gunfight-prod-*`, base `gunfight`) se migre une fois, avant de recevoir une
image récente : [runbooks/renommage-sol.md](runbooks/renommage-sol.md).

La préproduction se lance avec une image désignée par digest et n'expose pas
les ports de production :

```
export STAGING_IMAGE_REF='ghcr.io/compte/sol@sha256:...'
docker compose -f docker-compose.staging.yml up -d --wait
docker compose -f docker-compose.staging.yml down   # sans -v : volumes conservés
```

La variable `STAGING_IMAGE_REF` doit rester définie pour **toutes** les
commandes Compose sur ce fichier, y compris `logs` et `down` : Compose résout
le modèle entier à chaque appel.

## Sauvegarde et restauration

Depuis le dossier de déploiement (avec `.env` et les deux fichiers Compose) :

```
bash scripts/sauvegarder.sh
```

Le script crée `backups/<horodatage>/` avec trois archives : `base.sql.gz` (dump
MariaDB), `txdata.tar.gz` (volume txAdmin) et `maps.tar.gz` (données `gf_maps`),
plus `jeu.tar.gz` (ancien fichier des personnages, photos des menus, véhicules) et un `manifeste.sha256`. Il utilise la surcouche prod et exige `IMAGE_REF`.

Options facultatives :

- `AGE_RECIPIENT=age1…` : chiffre chaque archive en `.age` et supprime le clair ;
- `RCLONE_REMOTE=s3:bucket/sol` : copie le dossier horodaté hors site ;
- verrou `backups/.sauvegarde.lock` : refuse deux sauvegardes simultanées.

La rétention conserve les **14 sauvegardes quotidiennes** les plus récentes
(une par jour) et les **4 hebdomadaires** les plus récentes (une par semaine
ISO), puis supprime les autres dossiers horodatés. Les archives `*.age` et
`backups/` sont ignorés par Git.

Pour vérifier une sauvegarde sans rien écraser :

```
bash scripts/restaurer.sh --verifier backups/<horodatage>
```

Pour l'extraire hors production et l'importer dans une pile jetable
(`sol-restore`, volumes séparés, aucun port publié) :

```
bash scripts/restaurer.sh --oui --destination restauration/<horodatage> backups/<horodatage>
```

La procédure complète, y compris la bascule réelle en production, est dans
[runbooks/restauration.md](runbooks/restauration.md). Le script
`restaurer.sh` ne touche **jamais** aux volumes `sol-prod-*`.

## Outils d'exploitation et runbooks

Les outils d'exploitation vivent dans `scripts/` et sont documentés par des
runbooks courts, à suivre le jour de l'incident plutôt qu'à réinventer :

| Besoin | Outil | Runbook |
|---|---|---|
| constater une panne | `scripts/verifier-sante.sh` | [incident](runbooks/incident.md) |
| déployer un digest | `scripts/deployer.sh` | [mise à jour](runbooks/mise-a-jour.md) |
| sauvegarder | `scripts/sauvegarder.sh` | [restauration](runbooks/restauration.md) |
| vérifier/extraire une sauvegarde | `scripts/restaurer.sh` | [restauration](runbooks/restauration.md) |
| remplacer un secret | procédures manuelles | [rotation](runbooks/rotation-secrets.md) |
| vérifier la protection de `main` | `gh api repos/quentingimenez/SOL/rulesets` | [protection](protection-branche.md) |

## Structure cible

```
production   docker-compose.yml + docker-compose.prod.yml, digest GHCR
préprod      docker-compose.staging.yml, projet sol-staging, ports 30121/40121
sauvegardes  backups/ (14 quotidiennes + 4 hebdomadaires, chiffrement age optionnel)
restauration restauration/ (extraction locale, pile jetable sol-restore)
décisions    docs/adr/ (protection de branche, FXServer épinglé, méthode, architecture cible, charte NUI)
```

## État réel à ne pas surinterpréter

- la protection GitHub de `main` est **active** (ruleset « Protection de
  main », dépôt public) ;
- `cosign` est appelé s'il est présent au déploiement, mais la CI ne signe pas
  encore les images ; FXServer est en revanche épinglé par `.fxserver-version`
  (URL + SHA256) et l'image est scannée par Trivy sur les PR et sur chaque
  image publiée ;
- le conteneur tourne en **non-root** (`fivem`, uid 10001) avec `cap_drop: ALL`
  et `no-new-privileges` ; le système de fichiers n'est pas encore monté en
  `read_only` ;
- la préproduction monte les **mêmes secrets** que la production (licence,
  mots de passe base, clé Steam), mais dans des volumes et des noms distincts.
  Ne la lance pas en parallèle sans accepter le partage de la licence et des
  identifiants de base ;
- les volumes `sol-prod-*` créés avant le passage non-root appartiennent à
  `root` : avant le premier démarrage durci, applique la procédure de migration
  décrite dans [runbooks/mise-a-jour.md](runbooks/mise-a-jour.md).
