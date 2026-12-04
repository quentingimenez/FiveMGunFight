# ADR 0021 — Le projet s'appelle SOL

- **Statut** : accepté le 2026-12-04
- **Date** : 2026-12-04
- **Décideurs** : propriétaire du dépôt (décision prise en conversation)

## Contexte

Le serveur se présente déjà aux joueurs comme « SOL PVP » sur l'écran de
chargement, alors que le dépôt, les images, la base, les volumes, le dossier
des ressources et les textes en jeu portaient encore l'ancien nom du projet.
Deux noms pour une même chose se croisent dans la documentation, dans les
commandes d'exploitation et à l'écran.

## Options

1. **Ne renommer que les textes vus par les joueurs** : rejetée. Les noms
   techniques (images, volumes, base) restent ceux d'un projet qui n'existe
   plus, et chaque nouveau document doit choisir entre les deux.
2. **Tout renommer sauf ce qui porte des données de production** : rejetée par
   le propriétaire. Elle évite une migration, mais garde l'ancien nom
   précisément là où l'exploitant le lit tous les jours.
3. **Tout renommer** : retenue.

## Décision

- Le projet et le dépôt s'appellent **SOL** (`quentingimenez/SOL`). Les textes
  vus par les joueurs disent **SOL PVP** (nom du serveur, menus, plaque des
  véhicules, bot Discord).
- Les noms techniques prennent `sol` : images `ghcr.io/quentingimenez/sol` et
  `sol-discord-bot`, base et utilisateur MariaDB `sol`, volumes `sol-prod-*`,
  `sol-staging-*` et `sol_*`, conteneurs `SOL-*`, dossier
  `server-data/resources/[sol]/`, droit `sol.admin`, fonte « SOL Display ».
- Le renommage se fait en deux temps, chacun dans sa PR : d'abord le nom du
  projet (cet ADR), ensuite le préfixe `gf_` des ressources, des événements,
  des tables et des variables, qui devient `sol_`.

## Conséquences

- Une installation existante ne suit pas toute seule : ses volumes, sa base et
  ses dossiers gardent l'ancien nom. Le passage est décrit pas à pas, avec son
  retour arrière, dans le runbook
  [renommage-sol](../runbooks/renommage-sol.md). Tant qu'il n'est pas fait, la
  production doit rester sur une image d'avant le renommage.
- Les nouvelles images sont de nouveaux paquets GHCR, privés à leur création.
- GitHub redirige l'ancienne adresse du dépôt ; les clones existants continuent
  de fonctionner, mais leur `origin` se met à jour avec
  `git remote set-url origin https://github.com/quentingimenez/SOL.git`.
- En développement, la pile Compose s'appelle `sol` : elle crée des volumes
  `sol_*` vides. Les anciens volumes `gunfight_*` restent sur le poste ; ils se
  copient comme en production ou se suppriment.
- Le droit `gunfight.admin` n'existe plus : un `add_ace` écrit à la main hors
  du dépôt doit citer `sol.admin`.
- Le dépôt GitHub est renommé **avant** la fusion de la PR : le workflow
  déduit le nom de l'image du nom du dépôt, et une image aux chemins `[sol]`
  publiée sous l'ancien nom serait tirée par une production pas encore migrée.
- Seuls le runbook de renommage, cet ADR, les renvois vers le runbook et
  l'exception de `.gitleaks.toml` (l'historique Git garde les fichiers d'armes
  sous l'ancien dossier) citent encore les anciens noms.

## Références

- [Runbook de renommage](../runbooks/renommage-sol.md)
