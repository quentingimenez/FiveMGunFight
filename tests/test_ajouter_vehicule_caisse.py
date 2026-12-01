"""Un véhicule ajouté par scripts/ajouter_vehicule.py entre dans la caisse Voitures.

La ligne écrite dans gf_vehicles/config.lua porte `caisse = true` : le véhicule
devient gagnable dans la caisse (gf_stats) et s'affiche au garage du casier
sans autre réglage.
"""

from __future__ import annotations

import importlib.util
import unittest
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
SCRIPT = RACINE / "scripts" / "ajouter_vehicule.py"

CONFIG = """Config = {}

Config.Vehicles = {
    { model = 'gstbisxl3', label = 'Bison XL Hellfire' },
}
"""


def charger():
    spec = importlib.util.spec_from_file_location("ajouter_vehicule", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module


class AjoutCaisse(unittest.TestCase):
    def test_nouveau_vehicule_marque_pour_la_caisse(self) -> None:
        module = charger()
        resultat = module.ajouter_config(CONFIG, "gtr", "Nissan GT-R")
        self.assertIn("model = 'gtr'", resultat)
        ligne = next(l for l in resultat.splitlines() if "model = 'gtr'" in l)
        self.assertIn("caisse = true", ligne)
        self.assertIn("label = 'Nissan GT-R'", ligne)

    def test_vehicule_deja_declare_inchange(self) -> None:
        module = charger()
        self.assertEqual(CONFIG, module.ajouter_config(CONFIG, "gstbisxl3", "Bison"))


if __name__ == "__main__":
    unittest.main()
