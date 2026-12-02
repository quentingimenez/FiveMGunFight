"""Garde-fou de taille des textures à l'ajout d'une arme.

Un .ytd de plus de 4 Mio est signalé, et l'import réel est refusé tant que
l'utilisateur n'a pas choisi --accepter-textures-lourdes. La limite est stricte :
un fichier de exactement 4 Mio passe.
"""

from __future__ import annotations

import importlib.util
import tempfile
import unittest
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
SCRIPT = RACINE / "scripts" / "ajouter_arme.py"
MIO = 1024 * 1024


def charger():
    spec = importlib.util.spec_from_file_location("ajouter_arme", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module


class TexturesLourdes(unittest.TestCase):
    def test_seuil_strict_a_4_mio(self) -> None:
        module = charger()
        with tempfile.TemporaryDirectory() as dossier:
            texture = Path(dossier) / "arme.ytd"
            texture.write_bytes(b"x" * (4 * MIO))
            self.assertEqual(module.textures_lourdes([texture]), [])
            texture.write_bytes(b"x" * (4 * MIO + 1))
            self.assertEqual(module.textures_lourdes([texture]), [texture])

    def test_seul_les_ytd_sont_regardes(self) -> None:
        module = charger()
        with tempfile.TemporaryDirectory() as dossier:
            modele = Path(dossier) / "arme.ydr"
            modele.write_bytes(b"x" * (5 * MIO))
            self.assertEqual(module.textures_lourdes([modele]), [])


if __name__ == "__main__":
    unittest.main()
