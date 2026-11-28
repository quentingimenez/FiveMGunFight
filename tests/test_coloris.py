#!/usr/bin/env python3
"""Coloris des armes : données du menu cohérentes avec le catalogue gf_core."""
from __future__ import annotations

import importlib.util
import json
import re
import unittest
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
GUNFIGHT = RACINE / 'server-data/resources/[gunfight]'
spec = importlib.util.spec_from_file_location('coloris_armes', RACINE / 'scripts/coloris_armes.py')
coloris = importlib.util.module_from_spec(spec)
spec.loader.exec_module(coloris)


class ColorisArmes(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.donnees = json.loads((GUNFIGHT / 'gf_menu/html/data/coloris.json').read_text(encoding='utf-8'))
        config = (GUNFIGHT / 'gf_core/config.lua').read_text(encoding='utf-8')
        cls.noms = re.findall(r"name\s*=\s*'(WEAPON_[A-Z0-9_]+)'", config)

    def test_familles_sans_mot_de_couleur(self) -> None:
        self.assertEqual(coloris.famille('WEAPON_AUGVVSBLUE2'), ('AUGVVS', 'BLUE2'))
        self.assertEqual(coloris.famille('WEAPON_LIMEGREENKAYSLIMESWITCH'), ('KAYSLIMESWITCH', 'LIMEGREEN'))
        self.assertEqual(coloris.famille('WEAPON_GLOCK17REDSWITCH'), ('GLOCK17SWITCH', 'RED'))
        self.assertEqual(coloris.famille('WEAPON_HK33VVS'), ('HK33VVS', None))
        self.assertEqual(coloris.famille('WEAPON_ROSE'), ('ROSE', None))

    def test_donnees_a_jour_avec_le_catalogue(self) -> None:
        attendu = {nom: info['famille'] for nom, info in coloris.calculer(self.noms, Path('/nulle-part')).items()}
        obtenu = {nom: info['famille'] for nom, info in self.donnees.items()}
        self.assertEqual(attendu, obtenu, 'relancer : py scripts/coloris_armes.py')

    def test_chaque_famille_a_plusieurs_coloris_et_des_couleurs_valides(self) -> None:
        familles: dict[str, int] = {}
        for nom, info in self.donnees.items():
            with self.subTest(arme=nom):
                self.assertIn(nom, self.noms)
                self.assertRegex(info['couleur'], r'^#[0-9a-f]{6}$')
            familles[info['famille']] = familles.get(info['famille'], 0) + 1
        self.assertTrue(familles)
        self.assertTrue(all(n >= 2 for n in familles.values()), familles)


if __name__ == '__main__':
    unittest.main()
