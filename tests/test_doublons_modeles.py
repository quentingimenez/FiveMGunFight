"""scripts/doublons_modeles.py : modèles 3D en double, et ce que le dépôt accepte.

Les règles sont testées sur de petits fichiers inventés ; la dernière classe
contrôle le vrai dépôt et refuse tout doublon absent de la référence.
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

RACINE = Path(__file__).resolve().parents[1]
SCRIPTS = RACINE / "scripts"
GUNFIGHT = "server-data/resources/[gunfight]"


def charger(nom: str):
    spec = importlib.util.spec_from_file_location(nom, SCRIPTS / f"{nom}.py")
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    sys.modules[spec.name] = module  # dataclasses et l'import entre scripts le demandent
    spec.loader.exec_module(module)
    return module


doublons = charger("doublons_modeles")


class Regles(unittest.TestCase):
    def test_empreinte_est_celle_de_git(self) -> None:
        with tempfile.TemporaryDirectory() as dossier:
            fichier = Path(dossier) / "a.ydr"
            fichier.write_bytes(b"hello\n")
            # Valeur publiée par la documentation de Git pour « hello\n ».
            self.assertEqual("ce013625030ba8dba906f756967f9e9ca394464a", doublons.empreinte(fichier))

    def test_empreinte_lit_tout_le_fichier(self) -> None:
        with tempfile.TemporaryDirectory() as dossier:
            a, b = Path(dossier) / "a.ydr", Path(dossier) / "b.ydr"
            a.write_bytes(b"x" * (1 << 20) + b"fin A")
            b.write_bytes(b"x" * (1 << 20) + b"fin B")
            self.assertNotEqual(doublons.empreinte(a), doublons.empreinte(b))

    def test_groupes(self) -> None:
        self.assertEqual([["a.ydr", "c.ydr"], ["b.ytd", "d.ytd"]],
                         doublons.grouper({"d.ytd": "2", "c.ydr": "1", "b.ytd": "2", "a.ydr": "1", "e.ydr": "3"}))

    def test_modele_normal(self) -> None:
        for nom, normal in (("w_x_hi.ydr", "w_x.ydr"), ("w_x+hi.ytd", "w_x.ytd"), ("v_hi.yft", "v.yft"),
                            ("w_x.ydr", None), ("w_x_hi.ytd", None), ("w_x+hi.ydr", None)):
            with self.subTest(nom=nom):
                self.assertEqual(normal, doublons.modele_normal(nom))

    def test_haute_qualite_inutile_si_tout_est_identique(self) -> None:
        self.assertEqual(["a+hi.ytd", "a_hi.ydr"], doublons.hd_inutiles(
            {"a.ydr": "1", "a_hi.ydr": "1", "a.ytd": "2", "a+hi.ytd": "2"}))
        self.assertEqual(["a_hi.ydr"], doublons.hd_inutiles({"a.ydr": "1", "a_hi.ydr": "1", "a.ytd": "2"}))
        self.assertEqual(["a+hi.ytd"], doublons.hd_inutiles({"a.ydr": "1", "a.ytd": "2", "a+hi.ytd": "2"}))

    def test_haute_qualite_gardee_si_un_fichier_differe(self) -> None:
        # Texture HD différente : le modèle HD identique est peut-être le seul à l'afficher.
        self.assertEqual([], doublons.hd_inutiles({"a.ydr": "1", "a_hi.ydr": "1", "a.ytd": "2", "a+hi.ytd": "3"}))
        # Modèle HD différent : ses textures sont peut-être cherchées dans +hi.
        self.assertEqual([], doublons.hd_inutiles({"a.ydr": "1", "a_hi.ydr": "4", "a.ytd": "2", "a+hi.ytd": "2"}))

    def test_haute_qualite_sans_modele_d_arme_gardee(self) -> None:
        # Dictionnaire de textures seul : on ne sait pas quel modèle s'en sert.
        self.assertEqual([], doublons.hd_inutiles({"a.ytd": "2", "a+hi.ytd": "2"}))

    def test_haute_qualite_de_vehicule_toujours_gardee(self) -> None:
        self.assertEqual([], doublons.hd_inutiles({"v.yft": "1", "v_hi.yft": "1", "v.ytd": "2", "v+hi.ytd": "2"}))
        self.assertEqual([], doublons.hd_inutiles({"v.yft": "1", "v.ydr": "5", "v.ytd": "2", "v+hi.ytd": "2"}))

    def test_haute_qualite_sans_modele_normal(self) -> None:
        fichiers = {"a_hi.ydr": "1", "b.ydr": "2", "b_hi.ydr": "3", "c+hi.ytd": "4", "c.ydr": "5"}
        self.assertEqual(["a_hi.ydr", "c+hi.ytd"], doublons.hd_orphelins(fichiers))
        self.assertEqual([], doublons.hd_inutiles(fichiers))

    def test_familles(self) -> None:
        for nom, attendu in (("w_pi_a_hi.ydr", "haute qualité"), ("w_pi_a_mag1+hi.ytd", "haute qualité"),
                             ("w_pi_a_mag1.ytd", "chargeur"), ("w_at_a.ydr", "accessoire"),
                             ("v.yft", "véhicule"), ("w_pi_a.ydr", "arme")):
            with self.subTest(nom=nom):
                self.assertEqual(attendu, doublons.famille(nom))

    def test_mesure_par_famille(self) -> None:
        inventaire = doublons.Inventaire(
            "disque",
            {"a_mag1.ytd": "1", "b_mag1.ytd": "1", "c_mag1.ytd": "1", "a.ydr": "2", "a_hi.ydr": "2", "d.ydr": "3"},
            {"a_mag1.ytd": 10, "b_mag1.ytd": 10, "c_mag1.ytd": 10, "a.ydr": 700, "a_hi.ydr": 700, "d.ydr": 5})
        fichiers, octets, groupes = doublons.mesurer(inventaire)
        self.assertEqual({"chargeur": 2, "haute qualité": 1}, dict(fichiers))
        self.assertEqual({"chargeur": 20, "haute qualité": 700}, dict(octets))
        self.assertEqual([(700, ["a.ydr", "a_hi.ydr"]), (20, ["a_mag1.ytd", "b_mag1.ytd", "c_mag1.ytd"])], groupes)

    def test_le_fichier_garde_n_est_jamais_la_haute_qualite(self) -> None:
        # « a+hi » est avant « a.ytd » dans l'ordre alphabétique.
        _, octets, _ = doublons.mesurer(doublons.Inventaire(
            "disque", {"a+hi.ytd": "1", "a.ytd": "1"}, {"a+hi.ytd": 9, "a.ytd": 9}))
        self.assertEqual({"haute qualité": 9}, dict(octets))


class Reference(unittest.TestCase):
    """Format texte de la référence : pas de JSON, gitleaks lit « key », suivi d'une virgule, comme un secret."""

    def test_aller_retour(self) -> None:
        with tempfile.TemporaryDirectory() as dossier:
            fichier = Path(dossier) / "reference.txt"
            groupes = {"gf_vehicles": [], "gf_weapons": [["a.ytd", "b.ytd"], ["c.ydr", "d.ydr", "e.ydr"]]}
            doublons.ecrire_reference(fichier, groupes)
            self.assertEqual(groupes, doublons.lire_reference(fichier))

    def test_ecriture_sans_signe_gitleaks(self) -> None:
        with tempfile.TemporaryDirectory() as dossier:
            fichier = Path(dossier) / "reference.txt"
            doublons.ecrire_reference(fichier, {"gf_weapons": [["a.ytd", "b.ytd"], ["c.ydr", "d.ydr"]]})
            self.assertEqual("", "".join(c for c in fichier.read_text(encoding="utf-8") if c in ",:=|>?"))

    def test_nom_avec_signe_refuse_sans_rien_ecrire(self) -> None:
        with tempfile.TemporaryDirectory() as dossier:
            fichier = Path(dossier) / "reference.txt"
            with self.assertRaises(ValueError):
                doublons.ecrire_reference(fichier, {"gf_weapons": [["a,b.ytd", "c.ytd"]]})
            self.assertFalse(fichier.exists())

    def test_groupe_avant_une_section_refuse(self) -> None:
        with tempfile.TemporaryDirectory() as dossier:
            fichier = Path(dossier) / "reference.txt"
            fichier.write_text("a.ydr b.ydr" + chr(10), encoding="utf-8")
            with self.assertRaises(ValueError):
                doublons.lire_reference(fichier)


class Comparaison(unittest.TestCase):
    def test_rien_de_nouveau(self) -> None:
        self.assertEqual(([], []), doublons.comparer([["a", "b"]], [["a", "b"]]))

    def test_groupe_inconnu(self) -> None:
        self.assertEqual(([("b", "a"), ("c", "a")], []), doublons.comparer([["a", "b", "c"]], []))

    def test_fichier_ajoute_a_un_groupe_connu(self) -> None:
        self.assertEqual(([("0", "a")], []), doublons.comparer([["0", "a", "b"]], [["a", "b"]]))

    def test_doublon_disparu(self) -> None:
        self.assertEqual(([], ["b"]), doublons.comparer([["a", "c"]], [["a", "b", "c"]]))
        self.assertEqual(([], ["a", "b"]), doublons.comparer([], [["a", "b"]]))

    def test_echanger_un_doublon_contre_un_autre_est_refuse(self) -> None:
        nouveaux, perimes = doublons.comparer([["a", "c"]], [["a", "b"]])
        self.assertEqual([("c", "a")], nouveaux)
        self.assertEqual(["b"], perimes)

    def test_deux_groupes_connus_devenus_identiques(self) -> None:
        nouveaux, _ = doublons.comparer([["a", "b", "c", "d", "e"]], [["a", "b", "c"], ["d", "e"]])
        self.assertEqual([("d", "a"), ("e", "a")], nouveaux)

    def test_le_jumeau_annonce_est_le_fichier_normal(self) -> None:
        self.assertEqual(([("a+hi.ytd", "a.ytd")], []), doublons.comparer([["a+hi.ytd", "a.ytd"]], []))


class Depot(unittest.TestCase):
    """Dépôts jetables : disque, sparse-checkout, dossier absent."""

    def setUp(self) -> None:
        temporaire = tempfile.TemporaryDirectory(prefix="doublons-")
        self.addCleanup(temporaire.cleanup)
        self.racine = Path(temporaire.name)
        self.reference = self.racine / "reference.json"
        self.armes = self.racine / GUNFIGHT / "gf_weapons" / "stream"
        self.vehicules = self.racine / GUNFIGHT / "gf_vehicles" / "stream"
        for dossier in (self.armes, self.vehicules):
            dossier.mkdir(parents=True)
        (self.vehicules / "v.yft").write_bytes(b"voiture")
        (self.armes / "A.ydr").write_bytes(b"modele")
        (self.armes / "b.ydr").write_bytes(b"modele")
        (self.armes / "c.ydr").write_bytes(b"autre!")
        (self.armes / "lisez-moi.txt").write_bytes(b"modele")
        for nom, valeur in (("RACINE", self.racine), ("REFERENCE", self.reference)):
            remplacement = mock.patch.object(doublons, nom, valeur)
            remplacement.start()
            self.addCleanup(remplacement.stop)

    def lancer(self, *arguments: str) -> tuple[int, str, str]:
        sortie, erreurs = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(sortie), contextlib.redirect_stderr(erreurs):
            code = doublons.main(list(arguments))
        return code, sortie.getvalue(), erreurs.getvalue()

    def git(self, *arguments: str) -> None:
        subprocess.run(["git", "-C", str(self.racine), "-c", "user.name=t", "-c", "user.email=t@t", *arguments],
                       check=True, capture_output=True, timeout=60)

    def rendre_absent(self) -> None:
        """Dépôt Git dont gf_weapons/stream est suivi mais absent du disque."""
        if shutil.which("git") is None:
            self.skipTest("git absent")
        self.git("init", "-q")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "init")
        self.git("sparse-checkout", "set", "--no-cone", "/*", "!/server-data/resources/*gunfight*/gf_weapons/stream/*")
        self.assertFalse(self.armes.exists() and any(self.armes.iterdir()))

    def test_mesure(self) -> None:
        code, sortie, _ = self.lancer()
        self.assertEqual(0, code)
        self.assertIn("gf_weapons : 3 fichiers", sortie)
        self.assertIn("1 groupe(s), 1 fichier(s) en trop", sortie)
        self.assertIn("a.ydr, b.ydr", sortie)

    def test_meme_taille_ne_veut_pas_dire_identique(self) -> None:
        (self.vehicules / "w.yft").write_bytes(b"VOITURE")
        self.lancer("--ecrire-reference")
        self.assertEqual([], doublons.lire_reference(self.reference)["gf_vehicles"])

    def test_reference_puis_controle(self) -> None:
        self.assertEqual(0, self.lancer("--ecrire-reference")[0])
        self.assertEqual({"gf_weapons": [["a.ydr", "b.ydr"]], "gf_vehicles": []},
                         doublons.lire_reference(self.reference))
        self.assertEqual(0, self.lancer("--controle")[0])

    def test_controle_refuse_un_nouveau_doublon(self) -> None:
        self.lancer("--ecrire-reference")
        (self.armes / "d.ydr").write_bytes(b"autre!")
        code, _, erreurs = self.lancer("--controle")
        self.assertEqual(1, code)
        self.assertIn("gf_weapons/d.ydr est identique à c.ydr", erreurs)

    def test_controle_refuse_un_doublon_de_vehicule(self) -> None:
        self.lancer("--ecrire-reference")
        (self.vehicules / "w.yft").write_bytes(b"voiture")
        code, _, erreurs = self.lancer("--controle")
        self.assertEqual(1, code)
        self.assertIn("gf_vehicles/w.yft est identique à v.yft", erreurs)

    def test_controle_demande_de_noter_un_doublon_disparu(self) -> None:
        self.lancer("--ecrire-reference")
        (self.armes / "b.ydr").unlink()
        code, _, erreurs = self.lancer("--controle")
        self.assertEqual(1, code)
        self.assertIn("gf_weapons/b.ydr n'est plus un doublon", erreurs)

    def test_controle_refuse_une_haute_qualite_inutile_meme_acceptee(self) -> None:
        (self.armes / "c_hi.ydr").write_bytes(b"autre!")
        self.lancer("--ecrire-reference")
        code, sortie, _ = self.lancer()
        self.assertIn("haute qualité à retirer : 1 fichier(s)", sortie)
        code, _, erreurs = self.lancer("--controle")
        self.assertEqual(1, code)
        self.assertIn("gf_weapons/c_hi.ydr : haute qualité identique au modèle normal", erreurs)

    def test_controle_refuse_une_haute_qualite_sans_modele(self) -> None:
        (self.armes / "z_hi.ydr").write_bytes(b"seule")
        self.lancer("--ecrire-reference")
        code, _, erreurs = self.lancer("--controle")
        self.assertEqual(1, code)
        self.assertIn("gf_weapons/z_hi.ydr : modèle normal absent", erreurs)

    def test_dossier_absent_sans_git_est_annonce(self) -> None:
        self.lancer("--ecrire-reference")
        shutil.rmtree(self.armes)
        with mock.patch.object(doublons, "empreintes_absentes", return_value=None):
            code, sortie, _ = self.lancer("--controle")
            self.assertEqual(3, code)
            self.assertIn("gf_weapons : NON VÉRIFIÉE", sortie)
            self.assertIn("gf_vehicles : 0 écart", sortie)
            self.assertEqual(3, self.lancer()[0])
            avant = self.reference.read_text(encoding="utf-8")
            self.assertEqual(3, self.lancer("--ecrire-reference")[0])
            self.assertEqual(avant, self.reference.read_text(encoding="utf-8"))

    def test_dossier_absent_sans_git_n_efface_pas_un_ecart(self) -> None:
        self.lancer("--ecrire-reference")
        shutil.rmtree(self.armes)
        (self.vehicules / "w.yft").write_bytes(b"voiture")
        with mock.patch.object(doublons, "empreintes_absentes", return_value=None):
            self.assertEqual(1, self.lancer("--controle")[0])

    def test_dossier_absent_avec_git_lisible_ne_dit_pas_git_illisible(self) -> None:
        """Dossier supprimé, Git lisible, pas de sparse-checkout : le message ne doit pas accuser Git."""
        if shutil.which("git") is None:
            self.skipTest("git absent")
        self.lancer("--ecrire-reference")
        self.git("init", "-q")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "init")
        shutil.rmtree(self.armes)
        code, sortie, _ = self.lancer("--controle")
        self.assertEqual(3, code)
        self.assertIn("gf_weapons : NON VÉRIFIÉE", sortie)
        self.assertNotIn("Git illisible", sortie)

    def test_sparse_checkout_lu_dans_l_index(self) -> None:
        self.lancer("--ecrire-reference")
        self.rendre_absent()
        code, sortie, _ = self.lancer("--controle")
        self.assertEqual(0, code)
        self.assertIn("gf_weapons : 0 écart(s), lu sur index", sortie)
        code, sortie, _ = self.lancer()
        self.assertEqual(3, code)
        self.assertIn("gf_weapons : NON MESURÉE", sortie)

    def test_sparse_checkout_nouveau_fichier_identique_a_un_fichier_absent(self) -> None:
        self.lancer("--ecrire-reference")
        self.rendre_absent()
        self.armes.mkdir(parents=True, exist_ok=True)
        (self.armes / "d.ydr").write_bytes(b"autre!")
        code, sortie, erreurs = self.lancer("--controle")
        self.assertEqual(1, code)
        self.assertIn("disque et index", sortie)
        self.assertIn("gf_weapons/d.ydr est identique à c.ydr", erreurs)

    def test_fichier_supprime_mais_pas_commite(self) -> None:
        """Seuls les fichiers exclus par sparse-checkout viennent de l'index."""
        if shutil.which("git") is None:
            self.skipTest("git absent")
        self.lancer("--ecrire-reference")
        self.git("init", "-q")
        self.git("add", ".")
        self.git("commit", "-q", "-m", "init")
        (self.armes / "b.ydr").unlink()
        code, sortie, erreurs = self.lancer("--controle")
        self.assertEqual(1, code)
        self.assertIn("lu sur disque", sortie)
        self.assertIn("gf_weapons/b.ydr n'est plus un doublon", erreurs)

    def test_git_inutilisable(self) -> None:
        with mock.patch.object(doublons.subprocess, "run", side_effect=FileNotFoundError("git")):
            self.assertIsNone(doublons.empreintes_absentes(self.racine, GUNFIGHT))


class AjouterArme(unittest.TestCase):
    """scripts/ajouter_arme.py ne copie pas la haute qualité inutile."""

    def setUp(self) -> None:
        temporaire = tempfile.TemporaryDirectory(prefix="ajouter-arme-")
        self.addCleanup(temporaire.cleanup)
        racine = Path(temporaire.name)
        self.pack = racine / "pack"
        self.ressource = racine / "gf_weapons"
        (self.pack / "stream").mkdir(parents=True)
        (self.ressource / "data").mkdir(parents=True)
        (self.ressource / "stream").mkdir()
        (self.pack / "weapons.meta").write_text(
            "<Name>WEAPON_TEST</Name><Model>w_pi_test</Model><Group>GROUP_PISTOL</Group>", encoding="utf-8")
        (self.ressource / "fxmanifest.lua").write_text("files {\n    'data/**/*.meta',\n}\n", encoding="utf-8")
        self.config = racine / "config.lua"
        self.config.write_text("Config.Weapons = {\n    ak = { name = 'WEAPON_AK' },\n}\n", encoding="utf-8")
        self.module = charger("ajouter_arme")
        for nom, valeur in (("RESSOURCE", self.ressource), ("MANIFESTE", self.ressource / "fxmanifest.lua"),
                            ("INDEX", self.ressource / "data" / "index.json"), ("CONFIG_CORE", self.config),
                            ("PHOTOS", racine / "photos")):
            remplacement = mock.patch.object(self.module, nom, valeur)
            remplacement.start()
            self.addCleanup(remplacement.stop)
        # Contenus factices, sans en-tête de modèle : le poids a ses propres tests (test_poids_modeles.py).
        accepte = self.module.poids_modeles.AvisAjout("", [], 0)
        remplacement = mock.patch.object(self.module.poids_modeles, "examiner_ajout", return_value=accepte)
        remplacement.start()
        self.addCleanup(remplacement.stop)

    def pack_stream(self, **fichiers: bytes) -> None:
        for nom, contenu in fichiers.items():
            (self.pack / "stream" / nom.replace("__", "+").replace("DOT", ".")).write_bytes(contenu)

    def ajouter(self) -> str:
        sortie = io.StringIO()
        with mock.patch.object(sys, "argv", ["ajouter_arme.py", str(self.pack)]), contextlib.redirect_stdout(sortie):
            self.assertEqual(0, self.module.main())
        return sortie.getvalue()

    def copies(self) -> list[str]:
        return sorted(f.name for f in (self.ressource / "stream").iterdir())

    def test_haute_qualite_identique_non_copiee(self) -> None:
        self.pack_stream(W_pi_testDOTydr=b"m", w_pi_test_hiDOTydr=b"m", w_pi_testDOTytd=b"t", w_pi_test__hiDOTytd=b"t")
        sortie = self.ajouter()
        self.assertEqual(["w_pi_test.ydr", "w_pi_test.ytd"], self.copies())
        self.assertIn("2 fichier(s) 3D", sortie)
        self.assertIn("w_pi_test_hi.ydr non copié", sortie)
        self.assertNotIn("identique à W_", sortie)

    def test_haute_qualite_differente_copiee(self) -> None:
        self.pack_stream(w_pi_testDOTydr=b"m", w_pi_test_hiDOTydr=b"M", w_pi_testDOTytd=b"t", w_pi_test__hiDOTytd=b"t")
        self.ajouter()
        self.assertEqual(["w_pi_test+hi.ytd", "w_pi_test.ydr", "w_pi_test.ytd", "w_pi_test_hi.ydr"], self.copies())

    def test_doublon_d_une_autre_arme_signale(self) -> None:
        (self.ressource / "stream" / "w_pi_autre_mag1.ytd").write_bytes(b"chargeur")
        (self.ressource / "stream" / "w_pi_autre.ytd").write_bytes(b"CHARGEUR")
        (self.ressource / "stream" / "z.txt").write_bytes(b"chargeur")
        self.pack_stream(w_pi_testDOTydr=b"m", w_pi_test_mag1DOTytd=b"chargeur")
        sortie = self.ajouter()
        self.assertIn("w_pi_test_mag1.ytd identique à w_pi_autre_mag1.ytd", sortie)
        self.assertNotIn("identique à w_pi_autre.ytd", sortie)

    def test_relancer_le_meme_pack_ne_signale_rien(self) -> None:
        self.pack_stream(w_pi_testDOTydr=b"m")
        self.ajouter()
        self.assertNotIn("identique à", self.ajouter())

    def test_version_de_photo_inchangee_par_le_tri(self) -> None:
        """thumbVersion porte sur le pack entier : même valeur qu'avant le tri."""
        self.pack_stream(w_pi_testDOTydr=b"m", w_pi_test_hiDOTydr=b"m")
        self.ajouter()
        version = re.search(r"thumbVersion = '([0-9a-f]{16})'", self.config.read_text(encoding="utf-8"))
        self.assertIsNotNone(version)
        self.assertEqual("4112db44ecad770f", version.group(1))


class DepotReel(unittest.TestCase):
    def test_reference_du_depot_sans_signe_gitleaks(self) -> None:
        texte = doublons.REFERENCE.read_text(encoding="utf-8")
        self.assertEqual("", "".join(c for c in texte if c in ",:=|>?"))

    def test_aucun_nouveau_doublon(self) -> None:
        sortie = io.StringIO()
        with contextlib.redirect_stdout(sortie), contextlib.redirect_stderr(sortie):
            code = doublons.main(["--controle"])
        if code == 3:
            # Copie sparse montée sans son dépôt Git : rien à comparer, et on le dit.
            self.skipTest(sortie.getvalue().strip())
        self.assertEqual(0, code, sortie.getvalue())


if __name__ == "__main__":
    unittest.main()
