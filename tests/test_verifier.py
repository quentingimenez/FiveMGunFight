"""Tests de la commande unique de vérification et de l'obligation des outils.

`scripts/verifier.sh` doit échouer quand un outil manque, au lieu de
l'ignorer comme avant. `GF_OUTILS_MASQUES` permet de simuler une absence sans
désinstaller quoi que ce soit ; `GF_SANS_TESTS=1` évite la récursion quand le
script lance lui-même cette suite.
"""

from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from outils import bash, exiger

RACINE = Path(__file__).resolve().parents[1]


class OutilsObligatoires(unittest.TestCase):
    """`exiger` échoue sous GF_OUTILS_OBLIGATOIRES, sinon saute le test."""

    def test_outil_absent_echoue_quand_il_est_obligatoire(self) -> None:
        cas = unittest.TestCase()
        with mock.patch.dict(os.environ, {"GF_OUTILS_OBLIGATOIRES": "1"}, clear=True):
            try:
                exiger(cas, "lua", None)
            except unittest.SkipTest:
                self.fail("sauté au lieu d'échouer")
            except AssertionError as erreur:
                self.assertIn("outil obligatoire absent : lua", str(erreur))
            else:
                self.fail("aucune erreur levée")

    def test_outil_absent_saute_le_test_quand_il_est_facultatif(self) -> None:
        cas = unittest.TestCase()
        with mock.patch.dict(os.environ, {}, clear=True):
            try:
                exiger(cas, "lua", None)
            except unittest.SkipTest as saut:
                self.assertIn("lua absent", str(saut))
            except AssertionError as erreur:
                self.fail(f"échec au lieu d'un saut : {erreur}")
            else:
                self.fail("aucun saut levé")

    def test_outil_present_ne_leve_rien(self) -> None:
        exiger(self, "bash", "chemin/factice")


class VerifierStrict(unittest.TestCase):
    """Le script de vérification ne conclut plus au vert avec un outil absent."""

    def test_outils_masques_font_echouer_la_verification(self) -> None:
        executable = bash()
        exiger(self, "bash", executable)
        variables = os.environ.copy()
        variables["GF_SANS_TESTS"] = "1"
        variables["GF_OUTILS_MASQUES"] = "luacheck,ruff"
        resultat = subprocess.run(
            [executable, "scripts/verifier.sh"],
            cwd=str(RACINE),
            check=False,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=300,
            env=variables,
        )
        sortie = resultat.stdout + resultat.stderr
        self.assertEqual(resultat.returncode, 1, sortie)
        self.assertIn("outil absent : luacheck", sortie)
        self.assertIn("outil absent : ruff", sortie)
        self.assertNotIn("Toutes les vérifications sont passées", sortie)


SUITE_SAUTEE = """
import unittest


class Saut(unittest.TestCase):
    def test_simple(self):
        self.skipTest("copie partielle : 12 absents")

    def test_apostrophe(self):
        self.skipTest("pas d'outil")

    def test_passe(self):
        pass
"""


class TestsSautesVisibles(unittest.TestCase):
    """Un test sauté n'est pas un test passé : sa raison s'affiche."""

    def test_la_raison_de_chaque_saut_est_affichee(self) -> None:
        executable = bash()
        exiger(self, "bash", executable)
        with tempfile.TemporaryDirectory() as tmp:
            copie = Path(tmp)
            (copie / "scripts").mkdir()
            (copie / "tests").mkdir()
            shutil.copyfile(RACINE / "scripts" / "verifier.sh", copie / "scripts" / "verifier.sh")
            (copie / "tests" / "test_saut.py").write_text(SUITE_SAUTEE, encoding="utf-8")
            variables = os.environ.copy()
            variables.pop("GF_SANS_TESTS", None)
            variables["GF_OUTILS_MASQUES"] = (
                "luac5.4,luac5.3,luac,node,shellcheck,luacheck,lua5.4,lua,actionlint,hadolint,"
                "gitleaks,ruff,docker"
            )
            resultat = subprocess.run(
                [executable, "scripts/verifier.sh"],
                cwd=str(copie),
                check=False,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=300,
                env=variables,
            )
        sortie = resultat.stdout + resultat.stderr
        # Sous Windows, « python3 » est souvent le raccourci du Microsoft Store.
        exiger(self, "python", None if "outil absent : python" in sortie else "python")
        self.assertIn("ok      OK (skipped=2)", sortie)
        self.assertIn("la vérification n'est pas complète", sortie)
        self.assertIn("ce n'est pas une vérification complète", sortie)
        self.assertNotIn("Toutes les vérifications sont passées", sortie)
        lignes = [x.strip() for x in sortie.splitlines() if x.strip().startswith("saute")]
        self.assertEqual(
            ["saute   pas d'outil", "saute   copie partielle : 12 absents"], lignes, sortie
        )


if __name__ == "__main__":
    unittest.main()
