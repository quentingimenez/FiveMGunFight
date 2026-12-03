#!/usr/bin/env python3
"""Mesure les modèles 3D en double et empêche d'en ajouter de nouveaux.

Usage :
    py scripts/doublons_modeles.py                      mesure : groupes, octets, familles
    py scripts/doublons_modeles.py --controle           compare à la référence (CI)
    py scripts/doublons_modeles.py --ecrire-reference   enregistre l'état actuel

Deux fichiers sont des doublons s'ils sont identiques octet pour octet. La
référence (scripts/doublons_modeles.txt) liste ceux déjà connus : le contrôle
refuse tout fichier en plus, et demande de la réécrire quand un doublon disparaît.

Haute qualité : fichiers `<modèle>_hi.ydr` et `<modèle>+hi.ytd` livrés à côté du
modèle normal. Ce qui est prouvé ou non : docs/pieges-fivem.md § 10.

Si stream/ est absent (sparse-checkout), les empreintes viennent de l'index Git.
Si le dossier est absent sans être exclu par sparse-checkout, la ressource est
annoncée « NON VÉRIFIÉE ».

Codes de sortie : 0 conforme, 1 écart, 3 au moins une ressource non vérifiée.
"""

from __future__ import annotations

import argparse
import hashlib
import subprocess
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
DOSSIER = "server-data/resources/[gunfight]"
RESSOURCES = ("gf_vehicles", "gf_weapons")
MODELES = {".ydr", ".ytd", ".yft"}
REFERENCE = Path(__file__).resolve().with_suffix(".txt")
# Fin d'un fichier haute qualité -> fin du fichier normal.
HD = (("_hi.ydr", ".ydr"), ("+hi.ytd", ".ytd"), ("_hi.yft", ".yft"))


@dataclass
class Inventaire:
    """Modèles d'une ressource : {nom de fichier: empreinte} et tailles connues."""

    source: str  # "disque", "index", "disque et index" ou "absent"
    empreintes: dict[str, str]
    tailles: dict[str, int]


def empreinte(fichier: Path) -> str:
    """Empreinte Git d'un fichier : SHA-1 de « blob <taille> » puis du contenu."""
    calcul = hashlib.sha1(b"blob %d\0" % fichier.stat().st_size, usedforsecurity=False)
    with fichier.open("rb") as flux:
        while bloc := flux.read(1 << 20):
            calcul.update(bloc)
    return calcul.hexdigest()


def empreintes_absentes(racine: Path, chemin: str) -> dict[str, str] | None:
    """Fichiers suivis par Git mais exclus du disque (sparse-checkout).

    None si le dépôt Git n'est pas lisible : on ne sait alors pas ce qui manque.
    """
    try:
        sortie = subprocess.run(
            ["git", "-C", str(racine), "ls-files", "-z", "-s", "-t", "--", f":(literal){chemin}"],
            capture_output=True, text=True, encoding="utf-8", check=True, timeout=60,
        ).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    absentes = {}
    for ligne in sortie.split("\0"):
        if ligne.startswith("S "):  # S : skip-worktree ; format « S mode empreinte étape\tnom »
            infos, nom = ligne.split("\t", 1)
            if Path(nom).suffix.lower() in MODELES:
                absentes[Path(nom).name.lower()] = infos.split()[2]
    return absentes


def inventorier(racine: Path, ressource: str) -> Inventaire:
    """Empreintes des modèles d'une ressource, sur disque et dans l'index Git."""
    chemin = f"{DOSSIER}/{ressource}/stream"
    fichiers = {f.name.lower(): f for f in sorted((racine / chemin).rglob("*"))
                if f.is_file() and f.suffix.lower() in MODELES}
    absentes = empreintes_absentes(racine, chemin)
    tailles = {nom: f.stat().st_size for nom, f in fichiers.items()}
    if absentes:
        # Les tailles de l'index sont inconnues : tout le disque est lu.
        source = "disque et index" if fichiers else "index"
        return Inventaire(source, absentes | {nom: empreinte(f) for nom, f in fichiers.items()}, tailles)
    if not fichiers:
        return Inventaire("absent", {}, {})
    # Deux fichiers de tailles différentes ne sont pas identiques : inutile de les lire.
    combien = Counter(tailles.values())
    return Inventaire("disque", {nom: empreinte(f) if combien[tailles[nom]] > 1 else f"taille unique {tailles[nom]}"
                                 for nom, f in fichiers.items()}, tailles)


def modele_normal(nom: str) -> str | None:
    """Fichier normal d'un fichier haute qualité : « a_hi.ydr » -> « a.ydr »."""
    for fin, normale in HD:
        if nom.endswith(fin):
            return nom[: -len(fin)] + normale
    return None


def hd_inutiles(empreintes: dict[str, str]) -> list[str]:
    """Fichiers haute qualité d'armes qu'on peut retirer sans effet visible.

    Il faut que **tous** les fichiers haute qualité du modèle soient identiques
    aux normaux : sans eux, le modèle est dans le cas des armes livrées sans haute
    qualité. S'il en reste un différent, le retrait des autres n'est pas prouvé.
    Les véhicules sont exclus : leur `_hi.yft` change le niveau de détail choisi.
    """
    par_modele: dict[str, list[str]] = defaultdict(list)
    for nom in empreintes:
        if normal := modele_normal(nom):
            par_modele[normal.rsplit(".", 1)[0]].append(nom)
    return sorted(
        nom for modele, membres in par_modele.items() for nom in membres
        if f"{modele}.ydr" in empreintes and f"{modele}.yft" not in empreintes
        and all(empreintes.get(modele_normal(membre) or "") == empreintes[membre] for membre in membres)
    )


def hd_orphelins(empreintes: dict[str, str]) -> list[str]:
    """Fichiers haute qualité dont le fichier normal manque."""
    return sorted(nom for nom in empreintes
                  if (normal := modele_normal(nom)) and normal not in empreintes)


def grouper(empreintes: dict[str, str]) -> list[list[str]]:
    """Groupes d'au moins deux fichiers identiques, triés."""
    groupes: dict[str, list[str]] = defaultdict(list)
    for nom, valeur in empreintes.items():
        groupes[valeur].append(nom)
    return sorted(sorted(noms) for noms in groupes.values() if len(noms) > 1)


def a_garder(noms: list[str] | set[str]) -> str:
    """Fichier de référence d'un groupe : jamais la haute qualité si on peut l'éviter."""
    return min(noms, key=lambda nom: (modele_normal(nom) is not None, nom))


def comparer(groupes: list[list[str]], reference: list[list[str]]) -> tuple[list[tuple[str, str]], list[str]]:
    """Doublons apparus [(fichier, son jumeau)] et noms de la référence à retirer."""
    nouveaux: list[tuple[str, str]] = []
    encore: set[str] = set()
    for groupe in groupes:
        connus = max((set(r) & set(groupe) for r in reference), key=len, default=set())
        encore |= connus
        base = a_garder(connus or groupe)
        nouveaux += [(nom, base) for nom in groupe if nom not in connus and nom != base]
    return nouveaux, sorted({nom for r in reference for nom in r} - encore)


def famille(nom: str) -> str:
    """Famille d'un fichier pour la mesure."""
    if modele_normal(nom):
        return "haute qualité"
    if "_mag" in nom:
        return "chargeur"
    if nom.startswith("w_at_"):
        return "accessoire"
    return "véhicule" if nom.endswith(".yft") else "arme"


def mesurer(inventaire: Inventaire) -> tuple[Counter[str], Counter[str], list[tuple[int, list[str]]]]:
    """Fichiers et octets en trop par famille, puis groupes, du plus lourd au plus léger."""
    fichiers: Counter[str] = Counter()
    octets: Counter[str] = Counter()
    groupes = []
    for groupe in grouper(inventaire.empreintes):
        garde = a_garder(groupe)
        trop = 0
        for nom in groupe:
            if nom != garde:
                fichiers[famille(nom)] += 1
                octets[famille(nom)] += inventaire.tailles[nom]
                trop += inventaire.tailles[nom]
        groupes.append((trop, groupe))
    return fichiers, octets, sorted(groupes, key=lambda g: (-g[0], g[1]))


def mo(octets: int) -> str:
    return f"{octets / 1e6:.1f} Mo"


def afficher_mesure(ressource: str, inventaire: Inventaire, lignes: int) -> bool:
    """Affiche la mesure d'une ressource ; False si elle n'est pas mesurable."""
    if inventaire.source != "disque":
        print(f"{ressource} : NON MESURÉE, stream/ absent ou incomplet sur le disque "
              "(copie sparse ? « git sparse-checkout disable »)")
        return False
    fichiers, octets, groupes = mesurer(inventaire)
    print(f"{ressource} : {len(inventaire.empreintes)} fichiers, {mo(sum(inventaire.tailles.values()))}")
    print(f"  {len(groupes)} groupe(s), {fichiers.total()} fichier(s) en trop, {mo(octets.total())}")
    for nom, valeur in octets.most_common():
        print(f"  - {nom} : {fichiers[nom]} fichier(s) en trop, {mo(valeur)}")
    for trop, groupe in groupes[:lignes]:
        print(f"    {mo(trop):>9} en trop, {len(groupe)} × {mo(inventaire.tailles[groupe[0]])} : "
              f"{', '.join(groupe[:3])}{', …' if len(groupe) > 3 else ''}")
    inutiles = hd_inutiles(inventaire.empreintes)
    print(f"  haute qualité à retirer : {len(inutiles)} fichier(s), "
          f"{mo(sum(inventaire.tailles[nom] for nom in inutiles))}")
    for nom in inutiles:
        print(f"    {nom}")
    return True


def controler(ressource: str, inventaire: Inventaire, reference: list[list[str]]) -> list[str]:
    """Écarts d'une ressource par rapport à la référence (phrases à afficher)."""
    nouveaux, perimes = comparer(grouper(inventaire.empreintes), reference)
    ecarts = [f"{ressource}/{nom} est identique à {base} : voir docs/ajouter-un-modele.md, "
              "« Fichiers en double »" for nom, base in nouveaux]
    ecarts += [f"{ressource}/{nom} n'est plus un doublon : lancer "
               "py scripts/doublons_modeles.py --ecrire-reference" for nom in perimes]
    ecarts += [f"{ressource}/{nom} : haute qualité identique au modèle normal, à retirer"
               for nom in hd_inutiles(inventaire.empreintes)]
    ecarts += [f"{ressource}/{nom} : modèle normal absent" for nom in hd_orphelins(inventaire.empreintes)]
    return ecarts


# Format de la référence : voir docs/ajouter-un-modele.md, « Fichiers en double ».
SIGNES_INTERDITS = ",:=|>?[]"


def ecrire_reference(fichier: Path, groupes: dict[str, list[list[str]]]) -> None:
    """Une section « [ressource] », puis un groupe de noms par ligne, séparés par des espaces."""
    lignes = []
    for ressource, listes in groupes.items():
        lignes.append(f"[{ressource}]")
        for liste in listes:
            for nom in liste:
                if not nom or any(c.isspace() or c in SIGNES_INTERDITS for c in nom):
                    raise ValueError(f"nom impossible dans la référence : {nom!r}")
            lignes.append(" ".join(liste))
    fichier.write_text("\n".join(lignes) + "\n", encoding="utf-8", newline="\n")


def lire_reference(fichier: Path) -> dict[str, list[list[str]]]:
    """Lit la référence écrite par ecrire_reference : {ressource: [groupes de noms]}."""
    reference: dict[str, list[list[str]]] = {}
    ressource = None
    for ligne in fichier.read_text(encoding="utf-8").splitlines():
        ligne = ligne.strip()
        if not ligne:
            continue
        if ligne.startswith("[") and ligne.endswith("]"):
            ressource = ligne[1:-1]
            reference[ressource] = []
        elif ressource is None:
            raise ValueError(f"{fichier.name} : groupe de noms avant toute section [ressource]")
        else:
            reference[ressource].append(ligne.split())
    return reference


def main(arguments: list[str] | None = None) -> int:
    for flux in (sys.stdout, sys.stderr):
        if hasattr(flux, "reconfigure"):
            flux.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description="Modèles 3D en double (voir docs/ajouter-un-modele.md).")
    parser.add_argument("--controle", action="store_true", help="refuse tout doublon absent de la référence")
    parser.add_argument("--ecrire-reference", action="store_true", help="enregistre les doublons actuels")
    parser.add_argument("--lignes", type=int, default=10, help="nombre de groupes affichés (défaut : 10)")
    args = parser.parse_args(arguments)

    inventaires = {ressource: inventorier(RACINE, ressource) for ressource in RESSOURCES}
    absentes = [ressource for ressource, i in inventaires.items() if i.source == "absent"]
    for ressource in absentes:
        print(f"{ressource} : NON VÉRIFIÉE, stream/ absent du disque et non exclu par sparse-checkout")

    if args.ecrire_reference:
        if absentes:
            print("Référence inchangée : il manque des modèles.", file=sys.stderr)
            return 3
        ecrire_reference(REFERENCE, {r: grouper(i.empreintes) for r, i in inventaires.items()})
        print(f"Référence écrite : {REFERENCE.name}")
        return 0

    if args.controle:
        reference = lire_reference(REFERENCE)
        ecarts = []
        for ressource, inventaire in inventaires.items():
            if ressource not in absentes:
                trouves = controler(ressource, inventaire, reference.get(ressource, []))
                print(f"{ressource} : {len(trouves)} écart(s), lu sur {inventaire.source}")
                ecarts += trouves
        for ecart in ecarts:
            print(f"  {ecart}", file=sys.stderr)
        return 1 if ecarts else 3 if absentes else 0

    mesurees = [afficher_mesure(r, i, args.lignes) for r, i in inventaires.items() if r not in absentes]
    return 0 if all(mesurees) and not absentes else 3


if __name__ == "__main__":
    sys.exit(main())
