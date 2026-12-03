"""Table `degatsMeles` de gf_core/config_degats.lua : recopie fidèle des weapons.meta.

Chaque arme de gf_weapons/data/*/weapons.meta dont BulletsInBatch vaut plus de 1
(fusil à pompe) doit avoir une ligne avec son Damage et son BulletsInBatch exacts,
et la table ne contient aucune autre ligne.
"""

from __future__ import annotations

import math
import re
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

RACINE = Path(__file__).resolve().parents[1]
GF_WEAPONS = RACINE / "server-data" / "resources" / "[gunfight]" / "gf_weapons" / "data"
CONFIG = RACINE / "server-data" / "resources" / "[gunfight]" / "gf_core" / "config_degats.lua"

LIGNE_TABLE = re.compile(
    r"(WEAPON_\w+)\s*=\s*\{\s*damage\s*=\s*([\d.]+)\s*,\s*plombs\s*=\s*(\d+)\s*\}"
)


def armes_des_meta() -> dict[str, tuple[float, int]]:
    """Armes CWeaponInfo à plusieurs plombs : nom -> (Damage, BulletsInBatch)."""
    armes: dict[str, tuple[float, int]] = {}
    for chemin in sorted(GF_WEAPONS.glob("*/weapons.meta")):
        texte = chemin.read_bytes().decode("utf-8", errors="replace")
        # L'en-tête XML de ces fichiers porte un encodage mal écrit : on le retire.
        texte = re.sub(r"^\s*<\?xml[^>]*\?>", "", texte.lstrip("﻿"))
        for item in ET.fromstring(texte).iter("Item"):
            if item.get("type") != "CWeaponInfo":
                continue
            plombs = item.find("BulletsInBatch")
            if plombs is None or float(plombs.get("value")) <= 1:
                continue
            degats = item.find("Damage")
            valeur = float(degats.get("value")) if degats is not None else math.nan
            armes[item.findtext("Name")] = (valeur, int(float(plombs.get("value"))))
    return armes


def table_degats_meles() -> list[tuple[str, float, int]]:
    """Lignes de Config.ShotValidation.degatsMeles, dans l'ordre du fichier."""
    texte = CONFIG.read_text(encoding="utf-8")
    bloc = re.search(r"^Config\.ShotValidation\.degatsMeles\s*=\s*\{(.*?)\n\}", texte, re.DOTALL | re.MULTILINE)
    if bloc is None:
        return []
    return [(nom, float(d), int(p)) for nom, d, p in LIGNE_TABLE.findall(bloc.group(1))]


class TableDegatsMeles(unittest.TestCase):
    def test_table_recopie_les_weapons_meta(self) -> None:
        attendu = armes_des_meta()
        noms = [nom for nom, _, _ in table_degats_meles()]
        self.assertEqual(len(noms), len(set(noms)), "une arme est en double dans degatsMeles")
        obtenu = {nom: (d, p) for nom, d, p in table_degats_meles()}
        self.assertEqual(
            sorted(obtenu),
            sorted(attendu),
            "armes absentes de degatsMeles, ou en trop (les weapons.meta font foi)",
        )
        for nom, valeurs in attendu.items():
            self.assertEqual(
                obtenu[nom],
                valeurs,
                f"{nom} : Damage ou BulletsInBatch différent du weapons.meta",
            )


if __name__ == "__main__":
    unittest.main()
