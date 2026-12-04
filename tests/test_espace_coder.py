"""Tests de l'espace Coder du projet.

L'espace Coder est construit depuis `.devcontainer/devcontainer.json`, qui
désigne `docker/verifier/Dockerfile` : la même image que la CI, sans seconde
liste d'outils à tenir à jour. L'espace n'a pas de démon Docker ; l'image se
déclare par `GF_DANS_IMAGE_VERIFIER=1`, et `scripts/verifier-docker.sh` lance
alors `scripts/verifier.sh` directement au lieu de réclamer Docker.

Lancement local :  python -m unittest discover -s tests -v
En CI          :  python3 -m unittest discover -s tests -v
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from outils import bash, exiger

RACINE = Path(__file__).resolve().parents[1]
DEVCONTAINER = RACINE / ".devcontainer" / "devcontainer.json"
IMAGE = RACINE / "docker" / "verifier" / "Dockerfile"

# Limite de la commande qui envoie le Dockerfile au serveur Coder.
TAILLE_MAX = 16 * 1024


class Devcontainer(unittest.TestCase):
    """L'espace Coder se construit depuis l'image de vérification, et elle seule."""

    def reglages(self) -> dict:
        self.assertTrue(DEVCONTAINER.is_file(), ".devcontainer/devcontainer.json manquant")
        return json.loads(DEVCONTAINER.read_text(encoding="utf-8"))

    def test_devcontainer_designe_l_image_de_verification(self) -> None:
        dockerfile = self.reglages().get("build", {}).get("dockerfile")
        self.assertIsNotNone(dockerfile, "build.dockerfile absent")
        cible = (DEVCONTAINER.parent / dockerfile).resolve()
        self.assertEqual(
            cible,
            IMAGE.resolve(),
            "l'espace Coder doit avoir les outils de la CI : docker/verifier/Dockerfile",
        )

    def test_devcontainer_n_utilise_que_ce_que_coder_construit(self) -> None:
        # Le serveur Coder ne reçoit que le Dockerfile : ni features, ni
        # docker-compose, ni commande de création, ni contexte de construction.
        reglages = self.reglages()
        self.assertEqual(sorted(reglages), ["build", "name"])
        self.assertEqual(sorted(reglages["build"]), ["dockerfile"])

    def test_aucune_copie_du_dockerfile(self) -> None:
        copies = sorted(
            chemin.relative_to(RACINE).as_posix()
            for chemin in DEVCONTAINER.parent.rglob("*")
            if chemin.is_file() and "dockerfile" in chemin.name.lower()
        )
        self.assertEqual(
            copies, [], "une copie du Dockerfile divergerait de celle de la CI"
        )

    def test_image_se_construit_sans_fichier_du_depot(self) -> None:
        texte = IMAGE.read_text(encoding="utf-8")
        self.assertLessEqual(len(texte.encode("utf-8")), TAILLE_MAX)
        lignes = re.sub(r"\\[ \t]*\n", " ", texte).split("\n")
        for ligne in lignes:
            with self.subTest(ligne=ligne.strip()[:60]):
                self.assertIsNone(
                    re.match(r"\s*ONBUILD\s", ligne, re.IGNORECASE),
                    "ONBUILD est refusé par Coder",
                )
                copie = re.match(r"\s*(?:COPY|ADD)\s+((?:--\S+\s+)*)", ligne, re.IGNORECASE)
                if copie is not None:
                    self.assertTrue(
                        any(o.startswith("--from=") for o in copie.group(1).split()),
                        "Coder construit l'image sans le dépôt : pas de COPY ni d'ADD",
                    )

    def test_image_se_declare(self) -> None:
        declaration = re.search(
            r"(?m)^ENV\s+GF_DANS_IMAGE_VERIFIER=1\s*$", IMAGE.read_text(encoding="utf-8")
        )
        self.assertIsNotNone(
            declaration,
            "ENV GF_DANS_IMAGE_VERIFIER=1 absent : verifier-docker.sh reconnaît l'image à cette variable",
        )


# Faux `docker` : journalise chaque appel ; `info` échoue sur demande.
FAUX_DOCKER = r"""#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAUX_DOCKER_JOURNAL"
if [ "${1:-}" = "info" ] && [ "${GF_DOCKER_INFO_ECHEC:-0}" = "1" ]; then
  echo "Cannot connect to the Docker daemon" >&2
  exit 1
fi
exit 0
"""

# Faux `verifier.sh` : se signale et sort avec un code reconnaissable.
FAUX_VERIFIER = """#!/usr/bin/env bash
echo "VERIFIER DIRECT"
exit 7
"""


class VerifierDockerDansLImage(unittest.TestCase):
    """Dans l'image, la commande unique vérifie sans chercher Docker."""

    def setUp(self) -> None:
        executable = bash()
        exiger(self, "bash", executable)
        self.executable = executable
        temporaire = tempfile.TemporaryDirectory(prefix="espace-coder-")
        self.addCleanup(temporaire.cleanup)
        self.copie = Path(temporaire.name) / "depot"
        (self.copie / "scripts").mkdir(parents=True)
        shutil.copyfile(
            RACINE / "scripts" / "verifier-docker.sh",
            self.copie / "scripts" / "verifier-docker.sh",
        )
        (self.copie / "scripts" / "verifier.sh").write_text(
            FAUX_VERIFIER, encoding="utf-8", newline="\n"
        )
        self.bin = Path(temporaire.name) / "bin"
        self.bin.mkdir()
        faux_docker = self.bin / "docker"
        faux_docker.write_text(FAUX_DOCKER, encoding="utf-8", newline="\n")
        faux_docker.chmod(0o755)
        self.journal = Path(temporaire.name) / "journal.txt"
        self.journal.write_text("", encoding="utf-8")

    def lancer(
        self, *, dans_image: str | None, info_echec: bool = False
    ) -> subprocess.CompletedProcess[str]:
        environnement = os.environ.copy()
        environnement["PATH"] = os.pathsep.join(
            [str(self.bin), environnement.get("PATH", "")]
        )
        environnement["FAUX_DOCKER_JOURNAL"] = str(self.journal)
        environnement["GF_DOCKER_INFO_ECHEC"] = "1" if info_echec else "0"
        # Pas de nettoyage Docker en fin de course, ni de construction d'image.
        environnement["GF_GARDER_CACHE"] = "1"
        environnement["GF_VERIFIER_IMAGE"] = "sol-verifier:essai"
        # La suite tourne elle-même dans l'image : la variable y est déjà posée.
        environnement.pop("GF_DANS_IMAGE_VERIFIER", None)
        if dans_image is not None:
            environnement["GF_DANS_IMAGE_VERIFIER"] = dans_image
        return subprocess.run(
            [self.executable, "scripts/verifier-docker.sh"],
            cwd=str(self.copie),
            check=False,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=60,
            env=environnement,
        )

    def appels_docker(self) -> list[str]:
        return self.journal.read_text(encoding="utf-8").splitlines()

    def test_dans_l_image_verifie_sans_docker(self) -> None:
        resultat = self.lancer(dans_image="1", info_echec=True)
        sortie = resultat.stdout + resultat.stderr
        self.assertIn("VERIFIER DIRECT", sortie)
        self.assertEqual(resultat.returncode, 7, "le code de verifier.sh doit ressortir")
        self.assertNotIn("Docker est requis", sortie)
        self.assertEqual(self.appels_docker(), [], "Docker appelé alors qu'il est inutile")

    def test_hors_image_sans_demon_reclame_docker(self) -> None:
        resultat = self.lancer(dans_image=None, info_echec=True)
        sortie = resultat.stdout + resultat.stderr
        self.assertEqual(resultat.returncode, 1, sortie)
        self.assertIn("Docker est requis", sortie)
        self.assertNotIn("VERIFIER DIRECT", sortie)

    def test_hors_image_passe_par_le_conteneur(self) -> None:
        for valeur in (None, "0", ""):
            with self.subTest(dans_image=valeur):
                self.journal.write_text("", encoding="utf-8")
                resultat = self.lancer(dans_image=valeur)
                sortie = resultat.stdout + resultat.stderr
                self.assertEqual(resultat.returncode, 0, sortie)
                self.assertNotIn("VERIFIER DIRECT", sortie)
                lancements = [x for x in self.appels_docker() if x.startswith("run ")]
                self.assertEqual(len(lancements), 1, self.appels_docker())
                self.assertIn("sol-verifier:essai bash scripts/verifier.sh", lancements[0])


if __name__ == "__main__":
    unittest.main()
