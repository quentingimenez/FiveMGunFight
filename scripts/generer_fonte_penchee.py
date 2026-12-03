#!/usr/bin/env python3
"""Fabrique la fonte penchée des titres à partir de Saira Condensed 800.

Sans fonte italique, le navigateur penche lui-même les lettres droites mais
garde leur largeur : le haut de la dernière lettre dépasse de la boîte du texte
et toute boîte qui coupe (overflow: hidden, clip-path) le masque. Cette fonte
porte les lettres penchées ET la place qui manque : en fin de texte, et avant
une espace (où un retour à la ligne peut tomber), la lettre prend la largeur de
son encre. Une espace rend la place prise avant elle : l'écart entre deux mots
ne change pas.

    pip install fonttools==4.69.1 brotli==1.2.1
    python scripts/generer_fonte_penchee.py            # écrit les copies
    python scripts/generer_fonte_penchee.py --verifier # compare, sans écrire

Codes de sortie : 0 à jour, 1 écart (--verifier), 2 prérequis manquant.
"""

from __future__ import annotations

import argparse
import copy
import hashlib
import io
import math
import sys
from pathlib import Path

try:
    import brotli  # noqa: F401  (lu par fontTools pour écrire du woff2)
    from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
    from fontTools.pens.recordingPen import DecomposingRecordingPen
    from fontTools.pens.transformPen import TransformPen
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    from fontTools.ttLib import TTFont
    from fontTools.ttLib.tables import otTables
    from fontTools.ttLib.woff2 import WOFF2FlavorData
except ImportError as exc:
    print(
        f"Prérequis manquant : {exc.name} (pip install fonttools==4.69.1 brotli==1.2.1)",
        file=sys.stderr,
    )
    sys.exit(2)

RACINE = Path(__file__).resolve().parents[1]
RESSOURCES = RACINE / "server-data" / "resources" / "[gunfight]"
SOURCE = "saira-condensed-800.woff2"
SORTIE = "gunfight-display-800-italic.woff2"

# Même inclinaison que l'oblique fabriquée par Chromium (1/4, soit 14°) : les
# titres gardent leur dessin.
PENTE = 0.25
# Marge en millièmes de la taille : le navigateur coupe au pixel entier et le
# lissage bave d'un pixel. Mesuré sur 188 caractères, 18 tailles de 13 à 76 px :
# à 12, 486 cas perdent un pixel visible ; à 45, un seul ; à 60, aucun.
MARGE = 60
# « Saira » est un nom réservé par sa licence (OFL) : une version modifiée doit
# en porter un autre.
NOM = "Gunfight Display"
ESPACES = ("space", "uni00A0")


def _pencher(fonte) -> dict[str, int]:
    """Penche les contours et renvoie la place manquante de chaque glyphe."""
    jeu = fonte.getGlyphSet()
    glyphes, manque = {}, {}
    for nom in fonte.getGlyphOrder():
        trace = DecomposingRecordingPen(jeu)
        jeu[nom].draw(trace)
        stylo = TTGlyphPen(None)
        trace.replay(TransformPen(stylo, (1, 0, PENTE, 1, 0, 0)))
        glyphes[nom] = stylo.glyph()
    for nom, glyphe in glyphes.items():
        fonte["glyf"][nom] = glyphe
        glyphe.recalcBounds(fonte["glyf"])
        avance = fonte["hmtx"][nom][0]
        fonte["hmtx"][nom] = (avance, getattr(glyphe, "xMin", 0))
        # Avance nulle : accent combinant, posé sur la lettre d'avant.
        if avance and glyphe.numberOfContours:
            reste = glyphe.xMax - avance + MARGE
            if reste > 0:
                manque[nom] = reste
    # Les instructions de hinting décrivent les lettres droites.
    for table in ("fpgm", "prep", "cvt "):
        if table in fonte:
            del fonte[table]
    return manque


def _pencher_ancres(gpos) -> None:
    """Déplace les ancres d'accents comme les contours."""

    def ancre(point) -> None:
        if point is not None:
            point.XCoordinate += round(PENTE * point.YCoordinate)

    vues: set[int] = set()
    for recherche in gpos.LookupList.Lookup:
        for table in recherche.SubTable:
            for marques in (getattr(table, "MarkArray", None), getattr(table, "Mark1Array", None)):
                for element in marques.MarkRecord if marques else ():
                    if id(element.MarkAnchor) not in vues:
                        vues.add(id(element.MarkAnchor))
                        ancre(element.MarkAnchor)
            for bases, liste, champ in (
                (getattr(table, "BaseArray", None), "BaseRecord", "BaseAnchor"),
                (getattr(table, "Mark2Array", None), "Mark2Record", "Mark2Anchor"),
            ):
                for element in getattr(bases, liste) if bases else ():
                    for point in getattr(element, champ):
                        if point is not None and id(point) not in vues:
                            vues.add(id(point))
                            ancre(point)


def _reserver(fonte, manque: dict[str, int]) -> None:
    """Ajoute la place de fin : fonction GPOS « dist », toujours active."""
    tous = [nom for nom in fonte.getGlyphOrder() if nom != ".notdef"]
    espaces = [nom for nom in ESPACES if nom in fonte.getReverseGlyphMap()]
    lignes = ["@TOUS = [%s];" % " ".join(tous), "@FIN = [%s];" % " ".join(sorted(manque))]
    lignes.append("lookup PLACE {")
    lignes += [f"  pos {nom} {place};" for nom, place in sorted(manque.items())]
    lignes.append("} PLACE;")
    lignes.append("feature dist {")
    lignes.append("  lookup FIN { ignore pos @FIN' @TOUS; pos @FIN' lookup PLACE; } FIN;")
    lignes.append("  lookup ESPACE {")
    for nom, place in sorted(manque.items()):
        lignes += [
            f"    pos {nom} <0 0 {place} 0> {espace} <0 0 {-place} 0>;" for espace in espaces
        ]
    lignes.append("  } ESPACE;")
    lignes.append("} dist;")

    brouillon = copy.deepcopy(fonte)
    addOpenTypeFeaturesFromString(brouillon, "\n".join(lignes), tables=["GPOS"])
    ajout, gpos = brouillon["GPOS"].table, fonte["GPOS"].table
    decalage = len(gpos.LookupList.Lookup)
    for recherche in ajout.LookupList.Lookup:
        for table in recherche.SubTable:
            # Une recherche qui en appelle une autre porte son numéro : à décaler.
            _decaler(table, decalage)
        gpos.LookupList.Lookup.append(recherche)
    for enregistrement in ajout.FeatureList.FeatureRecord:
        enregistrement.Feature.LookupListIndex = [
            i + decalage for i in enregistrement.Feature.LookupListIndex
        ]
    assert [e.FeatureTag for e in ajout.FeatureList.FeatureRecord] == ["dist"]  # une seule fonction
    rang = len(gpos.FeatureList.FeatureRecord)
    gpos.FeatureList.FeatureRecord.extend(ajout.FeatureList.FeatureRecord)
    for script in gpos.ScriptList.ScriptRecord:
        # Aucune langue particulière dans la source : le test refuse un oubli.
        script.Script.DefaultLangSys.FeatureIndex.append(rang)


def _decaler(objet, decalage: int, vus: set[int] | None = None) -> None:
    """Décale les numéros de recherche cités dans une table de contexte."""
    vus = set() if vus is None else vus
    if id(objet) in vus:
        return
    vus.add(id(objet))
    if isinstance(objet, otTables.PosLookupRecord):
        objet.LookupListIndex += decalage
    elif isinstance(objet, list):
        for element in objet:
            _decaler(element, decalage, vus)
    elif hasattr(objet, "__dict__"):
        for element in vars(objet).values():
            _decaler(element, decalage, vus)


def _renommer(fonte, source: bytes) -> None:
    """Nom, graisse et style de la fonte modifiée."""
    # Empreinte de la fonte d'origine : le test voit une source changée sans
    # que la fonte penchée ait été refaite.
    empreinte = hashlib.sha256(source).hexdigest()
    noms = fonte["name"]
    for identifiant, valeur in (
        (1, f"{NOM} ExtraBold"),
        (2, "Italic"),
        (3, f"gunfight;GunfightDisplay-ExtraBoldItalic;{empreinte}"),
        (4, f"{NOM} ExtraBold Italic"),
        (5, "Version 1.000"),
        (6, "GunfightDisplay-ExtraBoldItalic"),
    ):
        noms.setName(valeur, identifiant, 3, 1, 0x409)
    fonte["post"].italicAngle = -math.degrees(math.atan(PENTE))
    fonte["head"].macStyle |= 0b10
    fonte["OS/2"].fsSelection = (fonte["OS/2"].fsSelection | 0b1) & ~0b1000000
    fonte["hhea"].caretSlopeRise, fonte["hhea"].caretSlopeRun = 4, 1


def generer(source: bytes) -> bytes:
    """Contenu de la fonte penchée, identique d'une exécution à l'autre."""
    fonte = TTFont(io.BytesIO(source), recalcTimestamp=False)
    manque = _pencher(fonte)
    _pencher_ancres(fonte["GPOS"].table)
    _reserver(fonte, manque)
    _renommer(fonte, source)
    # Sans transformation woff2 : tests/js/fonte_penchee.test.js lit les tables
    # telles quelles, sans bibliothèque de fontes.
    fonte.flavorData = WOFF2FlavorData(transformedTables=())
    fonte.flavor = "woff2"
    sortie = io.BytesIO()
    fonte.save(sortie)
    return sortie.getvalue()


def dossiers() -> list[Path]:
    """Dossiers de polices des pages qui embarquent la fonte droite."""
    return [source.parent for source in sorted(RESSOURCES.glob(f"*/html/fonts/{SOURCE}"))]


def main(argv: list[str] | None = None) -> int:
    """Écrit ou compare la copie de chaque page."""
    analyseur = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    analyseur.add_argument("--verifier", action="store_true")
    args = analyseur.parse_args(argv)
    code = 0
    for dossier in dossiers():
        contenu = generer((dossier / SOURCE).read_bytes())
        cible = dossier / SORTIE
        if args.verifier:
            if not cible.is_file() or cible.read_bytes() != contenu:
                print(f"écart : {cible.relative_to(RACINE)}")
                code = 1
        else:
            cible.write_bytes(contenu)
            print(f"{cible.relative_to(RACINE)} : {len(contenu)} octets")
    return code


if __name__ == "__main__":
    sys.exit(main())
