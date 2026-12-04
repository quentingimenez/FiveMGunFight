/* Paramètres du lobby : la fenêtre PARAMÈTRES de hub.js, quatre onglets (SON,
   AFFICHAGE, COMMANDES, VISEUR). Un interrupteur ne change qu'à la réponse du
   jeu (il est désactivé pendant l'attente) ; un texte reçu du jeu reste du
   texte. Callbacks de hub.lua (section « Paramètres ») : settingsGet,
   settingsSet, settingsCrosshair. Le son passe par window.LobbyMusique
   (musique.js) : etat() (cran du curseur, 0 à 100), reglerCran(cran),
   basculer(), abonner(fn). Dans le
   navigateur, Lobby et LobbyMusique sont pris sur window quand afficher ne les
   reçoit pas. ES5 strict, après app.js et musique.js ; les fonctions pures sont
   testées par tests/js/lobby_parametres.test.js.

   Structure DOM produite dans le corps (hub-body) fourni à afficher. Chaque
   rubrique remplace le contenu du corps.

   SON
     p.hub-empty                              « Aucune musique n’est installée… »,
                                              seul élément si le morceau est absent
     div.set-row                              volume
       div.set-texte
         span.set-label                       « Volume de la musique »
         span.set-aide                        « Joue dans le lobby, et s’arrête… »
       div.set-volume
         span.set-piste                       style --niveau (« 20% », 0 % si coupé)
           span.set-niveau                    niveau rempli, large de --niveau
           input.set-range                    type=range, min 0, max 100, step 1,
                                              aria-label
         span.set-value                       « 20 % » (espace insécable)
     div.set-row                              son du lobby
       div.set-texte
         span.set-label                       « Son du lobby »
         span.set-aide                        « Coupe la musique sans perdre… »
       button.btn.small.ghost.set-mute        « COUPER » ou « REMETTRE »

   AFFICHAGE
     p.hub-text                               intro
     div.set-row                              x3 : marqueur, fil, killcam
       div.set-texte
         span.set-label                       titre
         span.set-aide                        aide
       button.set-switch                      role=switch, aria-checked=true|false,
                                              aria-label=titre, texte ACTIVÉ ou
                                              DÉSACTIVÉ, disabled pendant l’attente
     Sans réponse du jeu : p.hub-empty « Chargement… » ou « Réglages indisponibles… »

   COMMANDES
     p.hub-text                               intro (mentionne « Raccourcis clavier »)
     div.set-row                              x1 par touche
       div.set-texte
         span.set-label                       libellé (ex. « Arme 1 »)
         span.set-aide                        « Seulement en mode… » ou « Touche fixe… »,
                                              absent sinon
       kbd.set-key                            touche seule (ex. « 3 »)
     Sans réponse du jeu : p.hub-empty (comme AFFICHAGE) ; liste vide : « Aucune commande… »

   VISEUR
     p.hub-text                               intro
     div.set-row
       div.set-texte
         span.set-label                       « Éditeur du viseur »
         span.set-aide                        « S’ouvre par-dessus le lobby. » ou
                                              « Indisponible, le menu pause… »
       button.btn.primary.set-viseur          « MODIFIER LE VISEUR », disabled si
                                              le menu pause n’est pas lancé
     Sans réponse du jeu : p.hub-empty (comme AFFICHAGE)
*/
(function (root, factory) {
  'use strict';
  var api = factory(root);
  if (typeof module === 'object' && module.exports) module.exports = api;
  else root.Parametres = api;
})(this, function (root) {
  'use strict';

  var ONGLETS = [
    { id: 'son', label: 'SON' },
    { id: 'affichage', label: 'AFFICHAGE' },
    { id: 'commandes', label: 'COMMANDES' },
    { id: 'viseur', label: 'VISEUR' }
  ];

  // Réglages d'AFFICHAGE, dans l'ordre d'affichage (clés de gf_ui/prefs.lua).
  var AFFICHAGE = [
    { cle: 'hitmarker', titre: 'Marqueur de touche',
      aide: 'Croix et chiffre des dégâts au centre de l’écran à chaque tir qui touche.' },
    { cle: 'killfeed', titre: 'Fil des éliminations',
      aide: 'Qui a éliminé qui, et avec quelle arme.' },
    { cle: 'killcam', titre: 'Killcam',
      aide: 'Après ta mort, revois la scène depuis l’écran de ton tueur. Désactivée, tu réapparais aussitôt.' }
  ];

  var LONG_LIBELLE = 48;
  var LONG_TOUCHE = 16;
  var LONG_MODE = 48;

  // Texte reçu du jeu : chaîne sans espaces en trop, bornée. Autre chose : ''.
  function texteBorne(valeur, max) {
    if (typeof valeur !== 'string') return '';
    var propre = valeur.trim();
    return propre.length > max ? propre.slice(0, max) : propre;
  }

  // Nombre borné entre min et max ; valeur non numérique ou non finie : min.
  function borne(valeur, min, max) {
    var n = Number(valeur);
    if (!isFinite(n)) return min;
    return Math.min(max, Math.max(min, n));
  }

  // Cran du curseur (0 à 100) -> « 20 % », avec une espace insécable. Valeur
  // non finie : 0 %. Le panneau affiche la position du curseur, pas le volume
  // audio : la course est progressive (musique.js, volumeCurseur).
  function pourcentage(cran) {
    return Math.round(borne(cran, 0, 100)) + ' %';
  }

  // Réglages d'AFFICHAGE avec leur état : actif, sauf si la préférence vaut exactement false.
  function reglagesAffichage(prefs) {
    var source = prefs && typeof prefs === 'object' ? prefs : {};
    return AFFICHAGE.map(function (r) {
      return { cle: r.cle, titre: r.titre, aide: r.aide, actif: source[r.cle] !== false };
    });
  }

  // Lignes de COMMANDES : seules les lignes lisibles passent (libellé et touche non vides).
  function lignesTouches(liste) {
    if (!Array.isArray(liste)) return [];
    var lignes = [];
    liste.forEach(function (t) {
      if (!t || typeof t !== 'object') return;
      var libelle = texteBorne(t.libelle, LONG_LIBELLE);
      var touche = texteBorne(t.touche, LONG_TOUCHE);
      if (!libelle || !touche) return;
      lignes.push({
        libelle: libelle,
        touche: touche,
        mode: texteBorne(t.mode, LONG_MODE),
        fixe: t.fixe === true
      });
    });
    return lignes;
  }

  var vue = null;            // fenêtre la plus récente ; les autres sont périmées
  var musiqueEcoutee = null; // musique à laquelle la vue est abonnée (une seule fois)

  // État de la musique, lu à chaque fois. Sans LobbyMusique : absente.
  function etatMusique(musique) {
    var e = musique && typeof musique.etat === 'function' ? musique.etat() : null;
    if (!e || typeof e !== 'object') return { disponible: false, cran: 0, muet: false };
    return { disponible: e.disponible === true, cran: Math.round(borne(e.cran, 0, 100)), muet: e.muet === true };
  }

  // Ligne d'un réglage : libellé et aide à gauche, commande ajoutée par l'appelant.
  function ligneReglage(Lobby, titre, aide) {
    var ligne = Lobby.el('div', 'set-row');
    var bloc = Lobby.el('div', 'set-texte');
    bloc.appendChild(Lobby.el('span', 'set-label', titre));
    if (aide) bloc.appendChild(Lobby.el('span', 'set-aide', aide));
    ligne.appendChild(bloc);
    return ligne;
  }

  // Message à la place des réglages reçus du jeu. Rend true s'il a été affiché.
  function sansDonnees(v) {
    if (v.etat === 'pret') return false;
    v.corps.appendChild(v.Lobby.el('p', 'hub-empty',
      v.etat === 'echec' ? 'Réglages indisponibles pour le moment.' : 'Chargement…'));
    return true;
  }

  // Message lisible pour un code d'erreur du jeu (NUI.errorText quand la page le fournit).
  function texteErreur(reponse, repli) {
    var code = reponse && typeof reponse === 'object' ? reponse.error : undefined;
    if (root.NUI && typeof root.NUI.errorText === 'function') return root.NUI.errorText(code, repli);
    return repli;
  }

  // Rebâtit le corps pour la rubrique choisie, avec les réglages déjà reçus.
  function dessiner(v) {
    v.son = null;
    v.interrupteurs = null;
    v.corps.replaceChildren();
    if (v.rubrique === 'son') dessinerSon(v);
    else if (v.rubrique === 'affichage') dessinerAffichage(v);
    else if (v.rubrique === 'commandes') dessinerCommandes(v);
    else dessinerViseur(v);
  }

  function dessinerSon(v) {
    var Lobby = v.Lobby;
    var musique = v.musique;
    var etat = etatMusique(musique);
    v.son = { disponible: etat.disponible, curseur: null, piste: null, valeur: null, bouton: null };
    if (!etat.disponible) {
      v.corps.appendChild(Lobby.el('p', 'hub-empty', 'Aucune musique n’est installée sur ce serveur.'));
      return;
    }

    var ligneVolume = ligneReglage(Lobby, 'Volume de la musique',
      'Joue dans le lobby, et s’arrête au lancement d’une partie.');
    var zone = Lobby.el('div', 'set-volume');
    var curseur = Lobby.el('input', 'set-range');
    curseur.type = 'range';
    curseur.min = '0';
    curseur.max = '100';
    curseur.step = '1';
    curseur.setAttribute('aria-label', 'Volume de la musique du lobby');
    var valeur = Lobby.el('span', 'set-value');
    // Niveau rempli : un élément sous le pouce, large de --niveau (pas de dégradé).
    var piste = Lobby.el('span', 'set-piste');
    piste.appendChild(Lobby.el('span', 'set-niveau'));
    piste.appendChild(curseur);
    zone.appendChild(piste);
    zone.appendChild(valeur);
    ligneVolume.appendChild(zone);
    curseur.addEventListener('input', function () {
      var cran = borne(curseur.value, 0, 100);
      valeur.textContent = pourcentage(cran);
      if (typeof musique.reglerCran === 'function') musique.reglerCran(cran);
    });
    v.corps.appendChild(ligneVolume);

    var ligneSon = ligneReglage(Lobby, 'Son du lobby', 'Coupe la musique sans perdre le volume réglé.');
    var bouton = Lobby.el('button', 'btn small ghost set-mute');
    bouton.type = 'button';
    bouton.addEventListener('click', function () {
      if (typeof musique.basculer === 'function') musique.basculer();
      majSon(v);
    });
    ligneSon.appendChild(bouton);
    v.corps.appendChild(ligneSon);

    v.son = { disponible: true, curseur: curseur, piste: piste, valeur: valeur, bouton: bouton };
    majSon(v);
  }

  // Remet la rubrique SON au niveau de la musique, en place (les lignes ne sont pas rebâties).
  function majSon(v) {
    var s = v.son;
    if (!s) return;
    var etat = etatMusique(v.musique);
    if (etat.disponible !== s.disponible) { dessiner(v); return; }
    if (!s.disponible) return;
    s.curseur.value = String(etat.cran);
    s.valeur.textContent = pourcentage(etat.cran);
    s.bouton.textContent = etat.muet ? 'REMETTRE' : 'COUPER';
    s.piste.style.setProperty('--niveau', (etat.muet ? 0 : Number(s.curseur.value)) + '%');
  }

  // Demande au jeu la valeur inverse. L'interrupteur ne change qu'à la réponse.
  function demanderPreference(v, item) {
    var actif = v.donnees.prefs[item.cle] !== false;
    var Lobby = v.Lobby;
    item.bouton.disabled = true;
    Lobby.send('settingsSet', { key: item.cle, value: !actif }).then(function (r) {
      item.bouton.disabled = false;
      if (r && r.ok === true) {
        if (r.prefs && typeof r.prefs === 'object') v.donnees.prefs = r.prefs;
        if (vue === v && v.visible()) majAffichage(v);
      } else {
        Lobby.toast(texteErreur(r, 'Le réglage n’a pas été enregistré.'), 'error');
      }
    });
  }

  // Interrupteurs remis d'après les préférences confirmées par le jeu.
  function majAffichage(v) {
    if (!v.interrupteurs) return;
    v.interrupteurs.forEach(function (item) {
      var actif = v.donnees.prefs[item.cle] !== false;
      item.bouton.setAttribute('aria-checked', actif ? 'true' : 'false');
      item.bouton.textContent = actif ? 'ACTIVÉ' : 'DÉSACTIVÉ';
    });
  }

  function dessinerAffichage(v) {
    if (sansDonnees(v)) return;
    var Lobby = v.Lobby;
    v.corps.appendChild(Lobby.el('p', 'hub-text', 'Ces réglages ne changent que ce que tu vois, sur ce poste.'));
    v.interrupteurs = [];
    reglagesAffichage(v.donnees.prefs).forEach(function (r) {
      var ligne = ligneReglage(Lobby, r.titre, r.aide);
      var bouton = Lobby.el('button', 'set-switch');
      bouton.type = 'button';
      bouton.setAttribute('role', 'switch');
      bouton.setAttribute('aria-label', r.titre);
      var item = { cle: r.cle, bouton: bouton };
      bouton.addEventListener('click', function () { demanderPreference(v, item); });
      ligne.appendChild(bouton);
      v.corps.appendChild(ligne);
      v.interrupteurs.push(item);
    });
    majAffichage(v);
  }

  function dessinerCommandes(v) {
    if (sansDonnees(v)) return;
    var Lobby = v.Lobby;
    v.corps.appendChild(Lobby.el('p', 'hub-text',
      'Pour changer une touche, ouvre Échap, puis Paramètres > Raccourcis clavier > FiveM.'));
    if (!v.donnees.touches.length) {
      v.corps.appendChild(Lobby.el('p', 'hub-empty', 'Aucune commande à afficher.'));
      return;
    }
    v.donnees.touches.forEach(function (t) {
      var note = '';
      if (t.mode) note = 'Seulement en mode ' + t.mode;
      else if (t.fixe) note = 'Touche fixe, non modifiable.';
      var ligne = ligneReglage(Lobby, t.libelle, note);
      ligne.appendChild(Lobby.el('kbd', 'set-key', t.touche));
      v.corps.appendChild(ligne);
    });
  }

  function dessinerViseur(v) {
    if (sansDonnees(v)) return;
    var Lobby = v.Lobby;
    var disponible = v.donnees.viseur === true;
    v.corps.appendChild(Lobby.el('p', 'hub-text', 'Le viseur se règle dans le menu pause, avec un aperçu.'));
    var ligne = ligneReglage(Lobby, 'Éditeur du viseur',
      disponible ? 'S’ouvre par-dessus le lobby.' : 'Indisponible, le menu pause n’est pas lancé.');
    var bouton = Lobby.el('button', 'btn primary set-viseur', 'MODIFIER LE VISEUR');
    bouton.type = 'button';
    bouton.disabled = !disponible;
    bouton.addEventListener('click', function () {
      bouton.disabled = true;
      Lobby.send('settingsCrosshair', {}).then(function (r) {
        bouton.disabled = false;
        if (!(r && r.ok === true && r.ouvert === true)) {
          Lobby.toast(texteErreur(r, 'Le menu pause ne s’ouvre pas pour le moment.'), 'error');
        }
      });
    });
    ligne.appendChild(bouton);
    v.corps.appendChild(ligne);
  }

  // Un changement de la musique (volume, coupure, morceau arrivé) est reporté dans SON.
  function surMusique() {
    if (vue && vue.visible()) majSon(vue);
  }

  // Ouvre la fenêtre PARAMÈTRES dans opts.body. Options : Lobby, body,
  // setTabs(onglets, actif, choisir), musique (LobbyMusique par défaut),
  // visible() (faux quand la fenêtre a changé de vue).
  function afficher(opts) {
    opts = opts || {};
    var Lobby = opts.Lobby || root.Lobby;
    var musique = opts.musique || root.LobbyMusique;
    var setTabs = opts.setTabs;
    if (!Lobby || typeof Lobby.send !== 'function' || !opts.body || typeof setTabs !== 'function') return;

    var v = {
      Lobby: Lobby,
      corps: opts.body,
      musique: musique,
      visible: typeof opts.visible === 'function' ? opts.visible : function () { return true; },
      rubrique: 'son',
      etat: 'attente',
      donnees: null,
      son: null,
      interrupteurs: null
    };
    vue = v;
    if (musique && typeof musique.abonner === 'function' && musique !== musiqueEcoutee) {
      musiqueEcoutee = musique;
      musique.abonner(surMusique);
    }

    function choisir(id) {
      var connu = ONGLETS.some(function (o) { return o.id === id; });
      if (!connu) return;
      v.rubrique = id;
      setTabs(ONGLETS, id, choisir);
      dessiner(v);
    }

    setTabs(ONGLETS, 'son', choisir);
    dessiner(v);

    // Une seule demande au jeu pour toute la fenêtre ; les rubriques reprennent sa réponse.
    Lobby.send('settingsGet', {}).then(function (r) {
      if (r && r.ok === true) {
        v.donnees = {
          prefs: r.prefs && typeof r.prefs === 'object' ? r.prefs : {},
          touches: lignesTouches(r.touches),
          viseur: r.viseur === true
        };
        v.etat = 'pret';
      } else {
        v.etat = 'echec';
      }
      // Réponse tardive : rien n'est dessiné si la fenêtre a changé de vue.
      if (vue === v && v.visible() && v.rubrique !== 'son') dessiner(v);
    });
  }

  return {
    ONGLETS: ONGLETS,
    reglagesAffichage: reglagesAffichage,
    lignesTouches: lignesTouches,
    pourcentage: pourcentage,
    afficher: afficher
  };
});
