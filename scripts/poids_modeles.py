#!/usr/bin/env python3
"""Poids en mémoire des modèles 3D : rapport, et règle commune des scripts d'ajout.

Usage :
    py scripts/poids_modeles.py                       les 30 fichiers les plus lourds
    py scripts/poids_modeles.py --limite 0            tous ceux au-dessus du seuil d'avertissement
    py scripts/poids_modeles.py --seuil 32            seulement au-dessus de 32 Mio
    py scripts/poids_modeles.py --ressources <dossier>  autre dossier server-data/resources
    py scripts/poids_modeles.py --nettoyer            retire ou abaisse les exceptions inutiles

La taille sur le disque ne dit rien : un fichier de 8 Mo peut en prendre 199 dans
le jeu. Le vrai poids est écrit dans l'en-tête RSC7 (16 octets) : pages de la forme
3D, puis pages des textures. C'est le calcul de FXServer
(citizenfx/fivem, ResourceStreamComponent.cpp, ConvertRSC7Size).

Les seuils et les exceptions sont dans scripts/poids_modeles.json. Guide :
docs/ajouter-un-modele.md, « Poids d'un modèle ». Ce script ne modifie aucun modèle.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from collections.abc import Iterable
from dataclasses import dataclass, replace
from pathlib import Path, PurePosixPath

RACINE = Path(__file__).resolve().parent.parent
RESSOURCES = RACINE / "server-data" / "resources"
REGLAGES = Path(__file__).resolve().parent / "poids_modeles.json"

MIO = 1024 * 1024
TAILLE_ENTETE = 16
EXTENSIONS = {".ydr", ".ytd", ".yft", ".ydd", ".ybn", ".ycd"}
# Ressources posées à la main, hors de Git (ADR 0009) : la CI ne les voit pas.
HORS_GIT = {"carspack"}
PALIERS_MIO = (16, 32, 64)

# Champs d'un mot de drapeaux RSC7 : (premier bit, largeur, pages de base par unité).
CHAMPS_PAGES = ((27, 1, 1), (26, 1, 2), (25, 1, 4), (24, 1, 8), (17, 7, 16),
                (11, 6, 32), (7, 4, 64), (5, 2, 128), (4, 1, 256))


# ---------------------------------------------------------------- Lecture
def taille_pages(drapeaux: int) -> int:
    """Octets décrits par un mot de drapeaux : taille de base x nombre de pages."""
    pages = sum(((drapeaux >> bit) & ((1 << largeur) - 1)) * unite for bit, largeur, unite in CHAMPS_PAGES)
    return (0x200 << (drapeaux & 0xF)) * pages


def lire_entete(entete: bytes) -> tuple[int, int] | None:
    """(octets de la forme 3D, octets des textures), ou None si ce n'est pas un modèle RSC7."""
    if len(entete) < TAILLE_ENTETE or entete[:4] != b"RSC7":
        return None
    return (taille_pages(int.from_bytes(entete[8:12], "little")),
            taille_pages(int.from_bytes(entete[12:16], "little")))


@dataclass(frozen=True)
class Poids:
    forme: int
    textures: int
    disque: int

    @property
    def memoire(self) -> int:
        return self.forme + self.textures


def peser(fichier: Path) -> Poids | None:
    with fichier.open("rb") as flux:
        lu = lire_entete(flux.read(TAILLE_ENTETE))
    return Poids(*lu, fichier.stat().st_size) if lu else None


def mesurer(ressources: Path) -> dict[str, Poids | None]:
    """Poids de chaque modèle, par chemin relatif au dossier des ressources."""
    mesures: dict[str, Poids | None] = {}
    for dossier, sous_dossiers, fichiers in os.walk(ressources):
        sous_dossiers[:] = sorted(d for d in sous_dossiers if d not in HORS_GIT)
        for nom in sorted(fichiers):
            chemin = Path(dossier) / nom
            if chemin.suffix.lower() in EXTENSIONS:
                mesures[chemin.relative_to(ressources).as_posix()] = peser(chemin)
    return mesures


# ---------------------------------------------------------------- Réglages
@dataclass(frozen=True)
class Reglages:
    avertir: int
    refuser: int
    exceptions: dict[str, int]


def lire_reglages(fichier: Path | None = None) -> Reglages:
    """Seuils et exceptions. ValueError en français si le fichier est faux."""
    fichier = fichier or REGLAGES

    def entier(valeur: object) -> bool:
        return isinstance(valeur, int) and not isinstance(valeur, bool) and valeur > 0

    try:
        donnees = json.loads(fichier.read_text(encoding="utf-8"))
    except (OSError, ValueError) as erreur:
        raise ValueError(f"{fichier.name} illisible : {erreur}") from None
    if not isinstance(donnees, dict) or set(donnees) != {"avertir_mio", "refuser_mio", "exceptions_octets"}:
        raise ValueError(f"{fichier.name} : il faut exactement avertir_mio, refuser_mio et exceptions_octets")
    avertir, refuser, exceptions = donnees["avertir_mio"], donnees["refuser_mio"], donnees["exceptions_octets"]
    if not entier(avertir) or not entier(refuser) or avertir > refuser:
        raise ValueError(f"{fichier.name} : avertir_mio et refuser_mio sont des entiers positifs, avertir_mio <= refuser_mio")
    if not isinstance(exceptions, dict) or not all(entier(octets) for octets in exceptions.values()):
        raise ValueError(f"{fichier.name} : exceptions_octets associe un chemin à un nombre d'octets")
    return Reglages(avertir * MIO, refuser * MIO, exceptions)


def texte_reglages(reglages: Reglages) -> str:
    return json.dumps({
        "avertir_mio": reglages.avertir // MIO,
        "refuser_mio": reglages.refuser // MIO,
        "exceptions_octets": dict(sorted(reglages.exceptions.items())),
    }, ensure_ascii=False, indent=2) + "\n"


# ---------------------------------------------------------------- Contrôle du dépôt
@dataclass(frozen=True)
class Controle:
    erreurs: list[str]
    non_verifies: list[str]


def mio(octets: int) -> str:
    return f"{octets / MIO:.1f}".replace(".", ",") + " Mio"


def controler(mesures: dict[str, Poids | None], reglages: Reglages, hors_copie: set[str]) -> Controle:
    """Compare les mesures aux réglages. `hors_copie` : modèles suivis mais absents de cette copie."""
    erreurs: list[str] = []
    for nom, poids in sorted(mesures.items()):
        exception = reglages.exceptions.get(nom)
        if poids is None:
            erreurs.append(f"{nom} : modèle illisible (pas d'en-tête RSC7), le jeu ne le chargera pas")
        elif poids.memoire <= reglages.refuser:
            if exception is not None:
                erreurs.append(f"{nom} : exception inutile, le fichier ne prend plus que {mio(poids.memoire)} "
                               "(lance : py scripts/poids_modeles.py --nettoyer)")
        elif exception is None:
            erreurs.append(f"{nom} : trop lourd, {mio(poids.memoire)} en mémoire pour {mio(reglages.refuser)} permis "
                           "(voir docs/ajouter-un-modele.md, « Poids d'un modèle »)")
        elif poids.memoire > exception:
            erreurs.append(f"{nom} : a grossi, {mio(poids.memoire)} en mémoire pour une exception de {mio(exception)}")
        elif poids.memoire < exception:
            erreurs.append(f"{nom} : allégé à {mio(poids.memoire)}, son exception de {mio(exception)} est trop large "
                           "(lance : py scripts/poids_modeles.py --nettoyer)")
    for nom in sorted(reglages.exceptions):
        if nom not in mesures and nom not in hors_copie:
            erreurs.append(f"{nom} : exception inutile, le fichier n'existe plus "
                           "(lance : py scripts/poids_modeles.py --nettoyer)")
    return Controle(erreurs, sorted(hors_copie - set(mesures)))


def modeles_hors_copie_git(ressources: Path) -> set[str] | None:
    """Modèles suivis par Git mais exclus de cette copie (sparse-checkout). None si Git est illisible."""
    git = shutil.which("git")
    if git is None:
        return None
    # « S » : Git sait que le fichier n'est volontairement pas sur le disque. Un
    # fichier simplement supprimé garde un autre repère et reste une erreur.
    resultat = subprocess.run([git, "ls-files", "-t", "-z", "--", "."], cwd=ressources, check=False,
                              capture_output=True, text=True, encoding="utf-8", errors="replace")
    if resultat.returncode != 0:
        return None
    noms = (ligne[2:] for ligne in resultat.stdout.split("\0") if ligne.startswith("S "))
    return {nom for nom in noms if PurePosixPath(nom).suffix.lower() in EXTENSIONS}


def modeles_hors_copie(ressources: Path, mesures: dict[str, Poids | None], reglages: Reglages) -> set[str]:
    connus = modeles_hors_copie_git(ressources)
    if connus is not None:
        return connus
    # Git illisible (copie de travail montée dans Docker) : on ne conclut à une
    # copie partielle que si le dossier ne contient plus un seul modèle.
    presents = {PurePosixPath(nom).parent for nom in mesures}
    return {nom for nom in reglages.exceptions if PurePosixPath(nom).parent not in presents}


def controler_depot(racine: Path, reglages: Reglages) -> Controle:
    ressources = racine / "server-data" / "resources"
    mesures = mesurer(ressources)
    return controler(mesures, reglages, modeles_hors_copie(ressources, mesures, reglages))


def nettoyer(mesures: dict[str, Poids | None], reglages: Reglages, hors_copie: set[str]) -> Reglages:
    """Retire ou abaisse des exceptions. N'en ajoute jamais, n'en relève jamais."""
    gardees: dict[str, int] = {}
    for nom, octets in reglages.exceptions.items():
        poids = mesures.get(nom)
        if poids is not None and poids.memoire > reglages.refuser:
            gardees[nom] = min(octets, poids.memoire)
        elif poids is None and (nom in mesures or nom in hors_copie):
            gardees[nom] = octets
    return replace(reglages, exceptions=gardees)


# ---------------------------------------------------------------- Scripts d'ajout
@dataclass(frozen=True)
class AvisAjout:
    refus: str                  # vide si tout passe
    avertissements: list[str]
    memoire: int


def examiner_ajout(fichiers: Iterable[Path], dossier: str) -> AvisAjout:
    """Avis sur les modèles d'un pack, avant toute écriture.

    `dossier` : dossier d'arrivée, relatif à server-data/resources. ValueError
    si scripts/poids_modeles.json est faux.
    """
    reglages = lire_reglages()
    refuses: list[str] = []
    exceptions: list[str] = []
    avertissements: list[str] = []
    conseils: list[str] = []
    total = 0
    for fichier in sorted(fichiers, key=lambda f: f.name.lower()):
        nom = fichier.name.lower()
        poids = peser(fichier)
        if poids is None:
            refuses.append(f"{nom} : modèle illisible (pas d'en-tête RSC7)")
            conseils.append("modèle illisible : prendre une version non protégée du pack, ou extraire l'archive "
                            "avec OpenIV ou CodeWalker et donner le dossier")
            continue
        total += poids.memoire
        if poids.memoire <= reglages.avertir:
            continue
        detail = (f"{nom} : {mio(poids.memoire)} en mémoire ({mio(poids.textures)} de textures, "
                  f"{mio(poids.forme)} de forme 3D, {mio(poids.disque)} sur le disque)")
        if poids.memoire <= max(reglages.refuser, reglages.exceptions.get(f"{dossier}/{nom}", 0)):
            avertissements.append(f"{detail} : textures lourdes ou forme 3D lourde, risque de chargement lent")
            continue
        refuses.append(detail)
        exceptions.append(f'"{dossier}/{nom}": {poids.memoire}')
        if poids.textures > poids.forme:
            conseils.append("réduire les textures (1024 px au plus pour une arme ou une voiture, 512 px pour un "
                            "chargeur), format DXT1 ou DXT5 avec mipmaps : OpenIV ou CodeWalker")
        else:
            conseils.append("simplifier la forme 3D (moins de triangles) : Blender, ou une autre version du modèle")
    if not refuses:
        return AvisAjout("", avertissements, total)
    titre = (f"Refusé, rien n'est écrit : {len(refuses)} fichier(s) trop lourd(s) ou illisible(s) "
             f"(limite : {reglages.refuser // MIO} Mio en mémoire par fichier).")
    lignes = [titre]
    lignes += [f"  - {r}" for r in refuses]
    lignes.append("Que faire :")
    lignes += [f"  - {c}" for c in dict.fromkeys(conseils)]
    if exceptions:
        lignes.append("  - en dernier recours, si l'utilisateur l'accepte : ajouter à « exceptions_octets » "
                      "de scripts/poids_modeles.json")
        lignes += [f"      {e}" for e in exceptions]
    lignes.append("Guide : docs/ajouter-un-modele.md, « Poids d'un modèle ».")
    return AvisAjout("\n".join(lignes), avertissements, total)


# ---------------------------------------------------------------- Rapport
MODELES_CITES = re.compile(r"<(?:Model|modelName|txdName)>\s*([^<\s]+)\s*<", re.IGNORECASE)


def proprietaires(donnees: Path) -> dict[str, set[str]]:
    """Nom de modèle -> armes (ou véhicules) qui le citent dans data/<NOM>/**/*.meta."""
    trouves: dict[str, set[str]] = {}
    for meta in donnees.rglob("*.meta"):
        nom = meta.relative_to(donnees).parts[0]
        for modele in MODELES_CITES.findall(meta.read_text(encoding="utf-8", errors="replace")):
            trouves.setdefault(modele.lower(), set()).add(nom)
    return trouves


def rapport(ressources: Path, mesures: dict[str, Poids | None], seuil: int, limite: int) -> str:
    caches: dict[Path, dict[str, set[str]]] = {}

    def armes(nom: str) -> str:
        chemin = PurePosixPath(nom)
        ressource = ressources / PurePosixPath(*chemin.parts[:chemin.parts.index("stream")]) if "stream" in chemin.parts \
            else ressources / chemin.parent
        if ressource not in caches:
            caches[ressource] = proprietaires(ressource / "data")
        modele = re.sub(r"(\+hi|_hi)$", "", chemin.stem.lower())
        return ", ".join(sorted(caches[ressource].get(modele, ()))) or "inconnue"

    lisibles = sorted(((n, p) for n, p in mesures.items() if p), key=lambda x: (-x[1].memoire, x[0]))
    lourds = [(n, p) for n, p in lisibles if p.memoire > seuil]
    montres = lourds[:limite] if limite else lourds
    total = (f"{sum(p.memoire for _, p in lisibles) / 1024 ** 3:.1f} Gio en mémoire pour "
             f"{sum(p.disque for _, p in lisibles) / 1000 ** 3:.1f} Go sur le disque").replace(".", ",")
    lignes = [f"{len(lisibles)} modèles, {total}"]
    lignes += [f"  plus de {palier} Mio : {sum(p.memoire > palier * MIO for _, p in lisibles)}" for palier in PALIERS_MIO]
    lignes += ["", f"{'Mio':>7}  {'textures':>8}  {'forme 3D':>8}  {'Mo disque':>9}  fichier  ->  arme ou véhicule"]
    for nom, poids in montres:
        colonnes = (f"{poids.memoire / MIO:7.1f}  {poids.textures / MIO:8.1f}  {poids.forme / MIO:8.1f}  "
                    f"{poids.disque / 1000 ** 2:9.1f}").replace(".", ",")
        lignes.append(f"{colonnes}  {PurePosixPath(nom).name}  ->  {armes(nom)}")
    if len(lourds) > len(montres):
        lignes.append(f"… et {len(lourds) - len(montres)} autre(s) (--limite 0 pour tout voir)")
    illisibles = sorted(n for n, p in mesures.items() if p is None)
    if illisibles:
        lignes.append("Modèles illisibles : " + ", ".join(illisibles))
    return "\n".join(lignes)


def main(argv: list[str] | None = None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description="Poids en mémoire des modèles 3D (voir docs/ajouter-un-modele.md).")
    parser.add_argument("--ressources", type=Path, default=RESSOURCES, help="dossier server-data/resources à lire")
    parser.add_argument("--seuil", type=float, help="poids minimal affiché, en Mio (défaut : seuil d'avertissement)")
    parser.add_argument("--limite", type=int, default=30, help="nombre de fichiers affichés, 0 pour tous (défaut : 30)")
    parser.add_argument("--nettoyer", action="store_true", help="retire ou abaisse les exceptions devenues inutiles")
    args = parser.parse_args(argv)
    try:
        reglages = lire_reglages()
    except ValueError as erreur:
        print(f"Erreur : {erreur}", file=sys.stderr)
        return 1
    ressources: Path = args.ressources.resolve()
    mesures = mesurer(ressources)
    if not mesures:
        print(f"Aucun modèle dans {ressources} : donne un autre dossier avec --ressources.", file=sys.stderr)
        return 1
    hors_copie = modeles_hors_copie(ressources, mesures, reglages)
    if hors_copie:
        print(f"Attention, copie partielle : {len(hors_copie)} modèle(s) absents du disque, non comptés.", file=sys.stderr)
    if args.nettoyer:
        propres = nettoyer(mesures, reglages, hors_copie)
        REGLAGES.write_text(texte_reglages(propres), encoding="utf-8", newline="\n")
        for nom, octets in sorted(reglages.exceptions.items()):
            if propres.exceptions.get(nom) != octets:
                reste = propres.exceptions.get(nom)
                print(f"{nom} : " + (f"exception abaissée à {mio(reste)}" if reste else "exception retirée"))
        print(f"{len(propres.exceptions)} exception(s) restante(s).")
        return 0
    seuil = reglages.avertir if args.seuil is None else int(args.seuil * MIO)
    print(rapport(ressources, mesures, seuil, args.limite))
    return 0


if __name__ == "__main__":
    sys.exit(main())
