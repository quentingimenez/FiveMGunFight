# ADR 0022 — Espace Coder construit depuis l'image de vérification

- **Statut** : accepté
- **Date** : 2026-12-04
- **Décideurs** : `@WardenPro`, `@Zhics`

## Contexte

Coder est installé sur le serveur. Un espace Coder est un Linux à part où un
agent lance les contrôles du projet sans Docker Desktop ni outil installé sur
le poste. Deux modèles Coder existaient déjà sur le serveur : `projet`, commun
à tous les projets, qui construit l'espace depuis le devcontainer du dépôt, et
des modèles propres à un seul projet.

Les conteneurs des espaces ne sont ni privilégiés ni reliés au socket Docker
de l'hôte : l'un ou l'autre donnerait les droits root sur le serveur.

Les contrôles du dépôt (niveaux T0 à T3 de la
[stratégie de test](../methode/strategie-de-test.md)) tournent tous dans une
seule image, [`docker/verifier/Dockerfile`](../../docker/verifier/Dockerfile),
la même en local et en CI.

## Décision

1. **Pas de modèle Coder propre au projet.** L'espace `fivemgunfight` utilise
   le modèle commun `projet`.
2. **Le devcontainer désigne l'image de vérification.**
   `.devcontainer/devcontainer.json` pointe sur `docker/verifier/Dockerfile` :
   l'espace a exactement les outils de la CI, et il n'existe pas de seconde
   liste d'outils qui pourrait diverger.
3. **Une seule commande partout.** L'image se déclare par
   `GF_DANS_IMAGE_VERIFIER=1` ; `scripts/verifier-docker.sh` y lance
   `scripts/verifier.sh` directement. Un agent suit la même consigne sur le
   poste, en CI et dans l'espace.
4. **Pas de Docker dans l'espace.** Le serveur réel (T4) reste sur le poste et
   dans le job `smoke` de la CI ; le client (T5) reste sur le poste.

## Conséquences

- Les niveaux T0 à T3 se lancent dans l'espace, sur le travail non commité.
- Un changement de `docker/verifier/Dockerfile` demande de reconstruire
  l'espace, ce qui arrête ce qui y tourne.
- Ce Dockerfile doit rester constructible seul : ni `COPY` ni `ADD` de
  fichiers du dépôt, pas d'`ONBUILD`, 16 Ko au plus
  (`tests/test_espace_coder.py`).
- Le T4 dans l'espace demanderait FXServer lancé sans Docker et une clé de
  licence Cfx.re déposée sur le serveur : ce serait une autre décision.

## Références

- [`docs/qualite.md`](../qualite.md#espace-coder)
- `.devcontainer/devcontainer.json`, `docker/verifier/Dockerfile`,
  `scripts/verifier-docker.sh`, `tests/test_espace_coder.py`
