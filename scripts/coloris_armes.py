#!/usr/bin/env python3
"""Regroupe les coloris d'une même arme et calcule la couleur de leur pastille.

Deux armes sont des coloris l'une de l'autre quand leurs noms ne diffèrent que
par un mot de couleur (WEAPON_AUGVVSBLUE, WEAPON_AUGVVSGOLD, WEAPON_AUGVVS…).
La couleur de la pastille vient de la photo de l'arme (gf_thumbs) : teinte
dominante des pixels colorés, ou gris clair / foncé pour une arme sans couleur.
Sans photo, une couleur par défaut est déduite du mot de couleur.

Le résultat est lu par le menu (casier et /armes) :
  gf_menu/html/data/coloris.json = { "WEAPON_X": { "famille": "...", "couleur": "#rrggbb" } }

Lancer depuis le dépôt après un ajout d'armes : py scripts/coloris_armes.py
"""
from __future__ import annotations

import argparse
import colorsys
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GUNFIGHT = ROOT / 'server-data/resources/[gunfight]'
CONFIG = GUNFIGHT / 'gf_core/config.lua'
PHOTOS = GUNFIGHT / 'gf_thumbs/thumbs/weapons'
SORTIE = GUNFIGHT / 'gf_menu/html/data/coloris.json'

# Mots de couleur des packs, du plus long au plus court (BLUE2 avant BLUE).
COULEURS = {
    'LIMEGREEN': '#7ed321', 'BLUE2': '#2ec5ff', 'PURPLE': '#9b51e0', 'ORANGE': '#ff8a1f',
    'YELLOW': '#f5d90a', 'CARTEL': '#b08d57', 'DRAGON': '#d0342c', 'BLACK': '#2b2b2b',
    'WHITE': '#ececec', 'GREEN': '#2ecc71', 'HONEY': '#f0a500', 'BLUE': '#2f6bff',
    'PINK': '#ff5fb2', 'GOLD': '#d4af37', 'PLAT': '#c9ced6', 'ROSE': '#f4a6c0',
    'GREY': '#8a8f98', 'RED': '#e53935',
}
MOTS = sorted(COULEURS, key=len, reverse=True)


def famille(nom: str) -> tuple[str, str | None]:
    """Nom sans son mot de couleur (suffixe, préfixe, puis milieu), et ce mot."""
    base = nom.removeprefix('WEAPON_')
    for mot in MOTS:
        if base.endswith(mot) and len(base) > len(mot):
            return base[: -len(mot)], mot
    for mot in MOTS:
        if base.startswith(mot) and len(base) > len(mot):
            return base[len(mot):], mot
    for mot in MOTS:
        i = base.find(mot)
        if 0 < i and i + len(mot) < len(base):
            return base[:i] + base[i + len(mot):], mot
    return base, None


NEUTRES = {'BLACK', 'WHITE', 'GREY', 'PLAT'}


def hexa(r: float, g: float, b: float) -> str:
    return '#%02x%02x%02x' % (round(r * 255), round(g * 255), round(b * 255))


def lisible(r: float, g: float, b: float, s_min: float = 0.55) -> str:
    """Teinte gardée, saturation et luminosité relevées pour une pastille lisible."""
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    return hexa(*colorsys.hsv_to_rgb(h, max(s, s_min), max(v, 0.75)))


def couleur_photo(chemin: Path, mot: str | None = None) -> str | None:
    """Couleur représentative d'une photo d'arme (fond transparent).

    Avec un mot de couleur (PINK, GOLD…), la teinte de ce mot est cherchée dans
    la photo, même pâle (armes pastel) ; noir, blanc, gris et platine gardent
    la couleur du mot.
    """
    if mot in NEUTRES:
        return COULEURS[mot]
    try:
        from PIL import Image
    except ImportError:
        return None
    if not chemin.is_file():
        return None
    image = Image.open(chemin).convert('RGBA')
    image.thumbnail((160, 80))
    pixels = [p for p in image.getdata() if p[3] > 200]
    if not pixels:
        return None
    if mot:
        cible = colorsys.rgb_to_hsv(*(int(COULEURS[mot][i:i + 2], 16) / 255 for i in (1, 3, 5)))[0]
        proches = []
        for r, g, b, _ in pixels:
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            ecart = min(abs(h - cible), 1 - abs(h - cible))
            if s > 0.12 and v > 0.2 and ecart < 0.07:
                proches.append((s, r, g, b))
        if len(proches) >= len(pixels) * 0.01:
            poids = sum(p[0] for p in proches)
            return lisible(*(sum(p[0] * p[i] for p in proches) / poids for i in (1, 2, 3)), s_min=0.45)
        return None
    bacs: dict[int, list[tuple[float, int, int, int]]] = {}
    for r, g, b, _ in pixels:
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        if s > 0.35 and v > 0.25:
            bacs.setdefault(int(h * 18) % 18, []).append((s * v, r, g, b))
    colores = sum(len(v) for v in bacs.values())
    if colores >= len(pixels) * 0.08:
        meilleur = max(bacs.values(), key=lambda liste: sum(p[0] for p in liste))
        poids = sum(p[0] for p in meilleur)
        return lisible(*(sum(p[0] * p[i] for p in meilleur) / poids for i in (1, 2, 3)))
    gris = sum(0.299 * r + 0.587 * g + 0.114 * b for r, g, b, _ in pixels) / len(pixels)
    return '#ececec' if gris > 150 else '#8a8f98' if gris > 80 else '#2b2b2b'


def calculer(noms: list[str], photos: Path) -> dict[str, dict[str, str]]:
    groupes: dict[str, list[tuple[str, str | None]]] = {}
    for nom in noms:
        base, mot = famille(nom)
        groupes.setdefault(base, []).append((nom, mot))
    resultat: dict[str, dict[str, str]] = {}
    for base, membres in sorted(groupes.items()):
        if len(membres) < 2 or sum(1 for _, mot in membres if mot) < 1:
            continue
        for nom, mot in membres:
            couleur = couleur_photo(photos / f'{nom}.png', mot) or COULEURS.get(mot or '', '#8a8f98')
            resultat[nom] = {'famille': base, 'couleur': couleur}
    return resultat


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--essai', action='store_true', help='affiche les familles sans rien écrire')
    args = parser.parse_args()
    noms = re.findall(r"name\s*=\s*'(WEAPON_[A-Z0-9_]+)'", CONFIG.read_text(encoding='utf-8'))
    resultat = calculer(noms, PHOTOS)
    familles: dict[str, list[str]] = {}
    for nom, info in resultat.items():
        familles.setdefault(info['famille'], []).append(nom.removeprefix('WEAPON_'))
    print(f'{len(familles)} famille(s), {len(resultat)} arme(s) regroupée(s)')
    for base, membres in familles.items():
        print(f'  {base} : {", ".join(membres)}')
    if not args.essai:
        SORTIE.parent.mkdir(parents=True, exist_ok=True)
        SORTIE.write_text(json.dumps(resultat, indent=2, sort_keys=True) + '\n', encoding='utf-8', newline='\n')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
