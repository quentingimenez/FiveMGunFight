/* Dessin du HUD de la killcam sur un contexte 2D. Module pur, sans DOM :
   il ne connait que les methodes de dessin listees par la specification.
   Toutes les coordonnees emises restent dans [0, largeur] x [0, hauteur]. */
(function (racine, fabrique) {
  'use strict';
  var api = fabrique(typeof require === 'function'
    ? require('./nettoyage.js') : racine.GFKillcamNettoyage);
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    racine.GFKillcamHudDessin = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function (N) {
  'use strict';

  var texte = N.texte;
  var nombre = N.nombre;
  var borner = N.borner;
  var couleur = N.couleur;
  var estObjet = N.estObjet;
  var booleen = N.booleen;

  function mesurer(d, contenu) { return N.mesurer(d.ctx, contenu); }
  function couper(d, contenu, largeurMax) { return N.couper(d.ctx, contenu, largeurMax); }

  var FOND = 'rgba(8,13,10,0.85)';
  var TEXTE = '#e9eeea';
  var TEXTE_DISCRET = '#aebbb2';
  var JAUNE = '#ffd84d';
  var ROUGE = '#ff4d5e';
  var VERT = '#3dff57';
  var BLEU = '#4ea8ff';

  function couleurEquipe(equipe) {
    if (equipe === 'A') return '#ff5a5f';
    if (equipe === 'B') return '#4ea8ff';
    return TEXTE;
  }

  function preparerTexte(d, valeur, largeurMax, caracteresMax, taille) {
    var contenu = texte(valeur, caracteresMax || 256);
    if (contenu === '') return null;
    d.ctx.font = 'bold ' + taille + 'px "Segoe UI", sans-serif';
    var largeur = mesurer(d, contenu);
    if (largeur > largeurMax) {
      contenu = couper(d, contenu, largeurMax);
      largeur = mesurer(d, contenu);
    }
    return { texte: contenu, largeur: largeur, police: d.ctx.font };
  }

  function tracer(d, prepare, x, y, style) {
    if (!prepare) return;
    d.ctx.fillStyle = style || TEXTE;
    d.ctx.textAlign = 'left';
    d.ctx.textBaseline = 'alphabetic';
    d.ctx.font = prepare.police;
    d.ctx.fillText(prepare.texte, borner(x, 0, d.w), borner(y, 0, d.h));
  }

  function rectanglePlein(d, x, y, largeur, hauteur, style) {
    var x1 = borner(nombre(x, 0), 0, d.w);
    var y1 = borner(nombre(y, 0), 0, d.h);
    var x2 = borner(nombre(x, 0) + nombre(largeur, 0), 0, d.w);
    var y2 = borner(nombre(y, 0) + nombre(hauteur, 0), 0, d.h);
    if (x2 <= x1 || y2 <= y1) return;
    d.ctx.fillStyle = style;
    d.ctx.fillRect(x1, y1, x2 - x1, y2 - y1);
  }

  function contour(d, x, y, largeur, hauteur, style, epaisseur) {
    var x1 = borner(nombre(x, 0), 0, d.w);
    var y1 = borner(nombre(y, 0), 0, d.h);
    var x2 = borner(nombre(x, 0) + nombre(largeur, 0), 0, d.w);
    var y2 = borner(nombre(y, 0) + nombre(hauteur, 0), 0, d.h);
    if (x2 <= x1 || y2 <= y1) return;
    d.ctx.strokeStyle = style;
    d.ctx.lineWidth = Math.max(0.5, nombre(epaisseur, 1));
    d.ctx.strokeRect(x1, y1, x2 - x1, y2 - y1);
  }

  function ligne(d, x1, y1, x2, y2, style, epaisseur) {
    d.ctx.strokeStyle = style;
    d.ctx.lineWidth = Math.max(0.5, nombre(epaisseur, 1));
    d.ctx.beginPath();
    d.ctx.moveTo(borner(nombre(x1, 0), 0, d.w), borner(nombre(y1, 0), 0, d.h));
    d.ctx.lineTo(borner(nombre(x2, 0), 0, d.w), borner(nombre(y2, 0), 0, d.h));
    d.ctx.stroke();
  }

  function fond(d, x, y, largeur, hauteur) {
    rectanglePlein(d, x, y, largeur, hauteur, FOND);
  }

  function formatTimer(valeur) {
    if (typeof valeur !== 'number' || !isFinite(valeur)) return null;
    var total = Math.max(0, Math.floor(valeur));
    var minutes = Math.floor(total / 60);
    var secondes = total % 60;
    return minutes + ':' + (secondes < 10 ? '0' : '') + secondes;
  }

  /* Libelles en deux lignes : « Équipe Rouge · Attaque », « Attaque de zone ·
     Manche 3 ». Sans separateur, une seule ligne. */
  function deuxLignes(valeur) {
    var contenu = texte(valeur, 160);
    var i = contenu.indexOf(' \u00b7 ');
    return i < 0 ? [contenu, ''] : [contenu.slice(0, i), contenu.slice(i + 3)];
  }

  function dessinerCote(d, cote, x, y, largeur, hauteur, largeurValeur, valeurADroite) {
    var k = d.k;
    fond(d, x, y, largeur, hauteur);
    var teinte = couleur(cote.color, '#8d9a91');
    var xValeur = valeurADroite ? x + largeur - largeurValeur : x;
    rectanglePlein(d, xValeur, y, largeurValeur, hauteur, teinte);

    var marge = 4 * k;
    var largeurTexte = Math.max(1, largeur - largeurValeur - 2 * marge);
    var xTexte = valeurADroite ? x + marge : x + largeurValeur + marge;
    var label = deuxLignes(cote.label);
    var y1 = label[1] ? y + 13 * k : y + 20 * k;

    tracer(d, preparerTexte(d, label[0], largeurTexte, 64, 11 * k), xTexte, y1, TEXTE);
    tracer(d, preparerTexte(d, label[1], largeurTexte, 64, 11 * k), xTexte, y1 + 14 * k, TEXTE);
    tracer(d, preparerTexte(d, cote.sub, largeurTexte, 64, 11 * k), xTexte,
      label[1] ? y1 + 28 * k : y1 + 16 * k, TEXTE_DISCRET);
    var valeur = preparerTexte(d, cote.value, Math.max(1, largeurValeur - 6 * k), 64, 20 * k);
    if (valeur) {
      tracer(d, valeur, xValeur + (largeurValeur - valeur.largeur) / 2, y + 31 * k, '#040705');
    }
  }

  /* Sous-titre : coupe en lignes aux puces quand il ne tient pas. */
  function lignesSousTitre(d, contenu, largeurMax) {
    var parties = texte(contenu, 160).split(/\s+\u2022\s+/);
    var lignes = [];
    var courante = '';
    d.ctx.font = 'bold ' + (11 * d.k) + 'px "Segoe UI", sans-serif';
    for (var i = 0; i < parties.length; i += 1) {
      var essai = courante ? courante + ' \u2022 ' + parties[i] : parties[i];
      if (courante && mesurer(d, essai) > largeurMax) {
        lignes.push(courante);
        courante = parties[i];
      } else {
        courante = essai;
      }
    }
    if (courante) lignes.push(courante);
    return lignes.slice(0, 2);
  }

  /* Bandeau : x 232 a 622 en 854x480. Le coin haut gauche reste a l heure, le
     cote droit (x >= 624) au kill feed. */
  function dessinerHud(d, hud) {
    var k = d.k;
    var y = 8 * k;
    var hauteur = 48 * k;
    var largeurCote = 136 * k;
    var largeurCentre = 118 * k;
    var largeurValeur = 40 * k;
    var xCentre = d.w / 2 - largeurCentre / 2;
    var largeurBandeau = largeurCentre + 2 * largeurCote;
    var gauche = estObjet(hud.left) ? hud.left : null;
    var droite = estObjet(hud.right) ? hud.right : null;

    function centrer(prepare, base, style) {
      if (prepare) tracer(d, prepare, d.w / 2 - prepare.largeur / 2, base, style);
    }

    fond(d, xCentre, y, largeurCentre, hauteur);
    var titre = deuxLignes(hud.title);
    centrer(preparerTexte(d, titre[0], largeurCentre - 6 * k, 64, 11 * k),
      y + (titre[1] ? 12 : 16) * k, TEXTE_DISCRET);
    centrer(preparerTexte(d, titre[1], largeurCentre - 6 * k, 64, 11 * k), y + 24 * k, TEXTE);
    var timer = formatTimer(hud.timer);
    if (timer !== null) {
      centrer(preparerTexte(d, timer, largeurCentre - 6 * k, 20, 20 * k), y + 43 * k,
        hud.timer <= 10 ? ROUGE : TEXTE);
    }

    if (gauche) dessinerCote(d, gauche, xCentre - largeurCote, y, largeurCote, hauteur, largeurValeur, true);
    if (droite) dessinerCote(d, droite, xCentre + largeurCentre, y, largeurCote, hauteur, largeurValeur, false);

    var base = y + hauteur + 14 * k;
    var lignes = lignesSousTitre(d, hud.subtitle, largeurBandeau - 10 * k);
    for (var i = 0; i < lignes.length; i += 1) {
      var sous = preparerTexte(d, lignes[i], largeurBandeau - 10 * k, 160, 11 * k);
      if (!sous) continue;
      fond(d, d.w / 2 - sous.largeur / 2 - 5 * k, base - 11 * k, sous.largeur + 10 * k, 15 * k);
      centrer(sous, base, '#c9d3cc');
      base += 15 * k;
    }

    var badge = estObjet(hud.badge) ? hud.badge : {};
    var prepBadge = preparerTexte(d, badge.text, Math.min(240 * k, largeurBandeau), 64, 11 * k);
    if (prepBadge) {
      fond(d, d.w / 2 - prepBadge.largeur / 2 - 5 * k, base - 11 * k, prepBadge.largeur + 10 * k, 15 * k);
      centrer(prepBadge, base, couleur(badge.color, TEXTE));
    }
  }

  /* La page ne montre qu une icone d arme : si la place manque, l arme tombe
     d abord, puis les deux noms sont coupes a parts egales. La victime reste
     toujours lisible. */
  function segmentsKillfeed(d, entree, largeurMax) {
    var tueur = texte(entree.killer, 64);
    var victime = texte(entree.victim, 64);
    var arme = texte(entree.weaponLabel, 64);
    var couleurVictime = couleurEquipe(entree.victimTeam);
    if (!tueur) {
      var place = Math.max(1, largeurMax - mesurer(d, 'MORT : '));
      if (mesurer(d, victime) > place) victime = couper(d, victime, place);
      return [{ t: 'MORT : ', c: TEXTE }, { t: victime, c: couleurVictime }];
    }
    var fleche = ' > ';
    if (arme && mesurer(d, tueur + ' [' + arme + ']' + fleche + victime) <= largeurMax) {
      tueur += ' [' + arme + ']';
    } else if (mesurer(d, tueur + fleche + victime) > largeurMax) {
      var reste = Math.max(2, largeurMax - mesurer(d, fleche));
      var lt = mesurer(d, tueur);
      var lv = mesurer(d, victime);
      var pourTueur = Math.max(reste / 2, reste - lv);
      var pourVictime = Math.max(reste / 2, reste - lt);
      if (lt > pourTueur) tueur = couper(d, tueur, pourTueur);
      if (lv > pourVictime) victime = couper(d, victime, pourVictime);
    }
    return [
      { t: tueur, c: couleurEquipe(entree.killerTeam) },
      { t: fleche, c: TEXTE },
      { t: victime, c: couleurVictime }
    ];
  }

  function dessinerKillfeed(d, liste) {
    var k = d.k;
    var hauteurLigne = 15 * k;
    var y = 10 * k;
    /* Le bandeau s'arrete a x=612 en 854x480 : le killfeed commence a x=624
       au plus a gauche et ne depasse jamais 225 de large. */
    var largeurMax = Math.max(1, Math.min(225 * k, d.w - 10 * k));
    var margeDroite = 5 * k;

    for (var i = 0; i < liste.length; i += 1) {
      var entree = liste[i];
      if (!estObjet(entree)) continue;
      d.ctx.font = 'bold ' + (11 * k) + 'px "Segoe UI", sans-serif';
      var segments = segmentsKillfeed(d, entree, largeurMax);
      var total = 0;
      for (var s = 0; s < segments.length; s += 1) total += mesurer(d, segments[s].t);

      var x = d.w - margeDroite - total;
      fond(d, x, y - 2 * k, total, hauteurLigne);
      if (booleen(entree.involvesMe)) {
        contour(d, x, y - 2 * k, total, hauteurLigne, VERT,
          Math.max(1, 1.5 * k));
      }

      var curseur = x;
      for (var j = 0; j < segments.length; j += 1) {
        var segment = segments[j];
        if (!segment.t) continue;
        d.ctx.font = 'bold ' + (11 * k) + 'px "Segoe UI", sans-serif';
        d.ctx.fillStyle = segment.c;
        d.ctx.textAlign = 'left';
        d.ctx.textBaseline = 'alphabetic';
        d.ctx.fillText(segment.t, borner(curseur, 0, d.w), borner(y + 11 * k, 0, d.h));
        curseur += mesurer(d, segment.t);
      }
      y += hauteurLigne + 2 * k;
      if (y > d.h) break;
    }
  }

  function dessinerNotifs(d, liste) {
    var k = d.k;
    var y = 0.34 * d.h;
    var largeurMax = Math.max(1, Math.min(d.w * 0.5, d.w - 20 * k));

    for (var i = 0; i < liste.length; i += 1) {
      var notif = liste[i];
      if (!estObjet(notif)) continue;
      var titre = texte(notif.title, 64);
      var clovers = nombre(notif.clovers, 0);
      var principal = clovers > 0
        ? '+' + Math.trunc(clovers) + ' trèfles' +
          (texte(notif.reason, 80) ? ' · ' + texte(notif.reason, 80) : '') +
          (nombre(notif.mult, 0) > 1 ? ' x' + nombre(notif.mult, 0) : '')
        : texte(notif.text, 160);
      if (!titre && !principal) continue;

      var prepTitre = preparerTexte(d, titre, largeurMax, 64, 11 * k);
      var prepPrincipal = preparerTexte(d, principal, largeurMax, 160, 11 * k);
      var largeur = Math.max(prepTitre ? prepTitre.largeur : 0,
        prepPrincipal ? prepPrincipal.largeur : 0) + 12 * k;
      var hauteur = prepTitre ? 30 * k : 16 * k;

      fond(d, 10 * k, y, largeur, hauteur);
      if (prepTitre) tracer(d, prepTitre, 14 * k, y + 12 * k, TEXTE_DISCRET);
      var style = notif.level === 'success' ? VERT
        : notif.level === 'error' ? '#ff5a5f' : TEXTE;
      tracer(d, prepPrincipal, 14 * k, y + (prepTitre ? 26 * k : 12 * k), style);
      y += hauteur + 2 * k;
      if (y > d.h) break;
    }
  }

  function dessinerMarqueur(d, marqueur) {
    var k = d.k;
    var x = d.w / 2;
    var y = d.h / 2;
    var bras = Math.max(2, 9 * k);
    var teinte = booleen(marqueur.fatal) ? ROUGE : TEXTE;
    var epaisseur = Math.max(1, 2 * k);
    ligne(d, x - bras, y - bras, x + bras, y + bras, teinte, epaisseur);
    ligne(d, x - bras, y + bras, x + bras, y - bras, teinte, epaisseur);
  }

  /* Chiffres de degats a droite du centre ; 0 n est pas affiche (comme la page). */
  function dessinerHits(d, liste) {
    if (!Array.isArray(liste) || liste.length === 0) return;
    var k = d.k;
    var centreX = d.w / 2;
    var centreY = d.h / 2;

    var x = centreX + 20 * k;
    var y = centreY + 12 * k;
    for (var i = 0; i < liste.length; i += 1) {
      var hit = liste[i];
      if (!estObjet(hit)) continue;
      var degats = nombre(hit.damage, 0);
      if (!(degats > 0)) continue;
      var prep = preparerTexte(d, String(Math.round(degats)),
        Math.max(1, d.w - x - 6 * k), 20, 12 * k);
      if (!prep) continue;
      fond(d, x - 3 * k, y - 11 * k, prep.largeur + 6 * k, 14 * k);
      tracer(d, prep, x, y, booleen(hit.fatal) ? ROUGE : TEXTE);
      y += 15 * k;
      if (y > d.h) break;
    }
  }

  function dessinerMedaille(d, medaille) {
    var k = d.k;
    var nombreSerie = Math.floor(nombre(medaille.count, 0));
    var libelle;
    var teinte;
    if (nombreSerie >= 7) {
      libelle = 'INARRÊTABLE x' + nombreSerie;
      teinte = '#b13bff';
    } else if (nombreSerie === 2) {
      libelle = 'DOUBLÉ';
      teinte = JAUNE;
    } else if (nombreSerie === 3) {
      libelle = 'TRIPLÉ';
      teinte = '#ffa23d';
    } else if (nombreSerie === 4) {
      libelle = 'QUADRUPLÉ';
      teinte = '#ff6b3d';
    } else if (nombreSerie === 5) {
      libelle = 'QUINTUPLÉ';
      teinte = '#ff3b5c';
    } else if (nombreSerie === 6) {
      libelle = 'SEXTUPLÉ';
      teinte = '#e23bff';
    } else {
      libelle = 'ÉLIMINÉ';
      teinte = '#ffffff';
    }

    var largeurMax = Math.max(1, d.w - 20 * k);
    var prepTitre = preparerTexte(d, libelle, largeurMax, 32, 20 * k);
    var prepVictime = preparerTexte(d, medaille.victim, largeurMax, 64, 12 * k);
    var largeur = Math.max(prepTitre ? prepTitre.largeur : 0,
      prepVictime ? prepVictime.largeur : 0) + 16 * k;
    var x = d.w / 2 - largeur / 2;
    var y = 0.62 * d.h;
    var hauteur = prepVictime ? 38 * k : 26 * k;

    fond(d, x, y - 20 * k, largeur, hauteur);
    if (prepTitre) tracer(d, prepTitre, d.w / 2 - prepTitre.largeur / 2, y, teinte);
    if (prepVictime) {
      tracer(d, prepVictime, d.w / 2 - prepVictime.largeur / 2, y + 16 * k, TEXTE);
    }
  }

  function dessinerAnnonce(d, annonce) {
    var k = d.k;
    var largeurMax = Math.max(1, d.w - 20 * k);
    var prepTitre = preparerTexte(d, annonce.title, largeurMax, 64, 22 * k);
    var prepSous = preparerTexte(d, annonce.subtitle, largeurMax, 160, 13 * k);
    if (!prepTitre && !prepSous) return;

    var largeur = Math.max(prepTitre ? prepTitre.largeur : 0,
      prepSous ? prepSous.largeur : 0) + 24 * k;
    var x = d.w / 2 - largeur / 2;
    var y = 0.25 * d.h;
    var hauteur = (prepTitre ? 26 * k : 0) + (prepSous ? 20 * k : 0) + 8 * k;

    fond(d, x, y - 22 * k, largeur, hauteur);
    if (prepTitre) tracer(d, prepTitre, d.w / 2 - prepTitre.largeur / 2, y, TEXTE);
    if (prepSous) {
      tracer(d, prepSous, d.w / 2 - prepSous.largeur / 2, y + 18 * k, '#c9d3cc');
    }
  }

  function dessinerJauge(d, x, y, largeur, libelle, valeur, teinteBarre) {
    var k = d.k;
    var mesure = nombre(valeur, 0);
    var affiche = Math.round(borner(mesure, 0, 100));
    var prep = preparerTexte(d, libelle + affiche, Math.max(1, 70 * k), 20, 11 * k);
    tracer(d, prep, x, y, TEXTE);

    var barreX = x + 78 * k;
    var barreLargeur = Math.max(0, largeur - 84 * k);
    var barreY = y - 8 * k;
    rectanglePlein(d, barreX, barreY, barreLargeur, 6 * k, '#2a332d');
    rectanglePlein(d, barreX, barreY, barreLargeur * (borner(mesure, 0, 100) / 100),
      6 * k, teinteBarre);
  }

  function dessinerVitalsEtItems(d, vitals, items) {
    var k = d.k;
    if (estObjet(vitals)) {
      var largeur = 230 * k;
      var hauteur = 54 * k;
      var x = d.w / 2 - largeur / 2;
      var y = d.h - 10 * k - hauteur;
      fond(d, x, y, largeur, hauteur);

      var sante = nombre(vitals.health, 0);
      dessinerJauge(d, x + 6 * k, y + 15 * k, largeur - 12 * k, 'VIE ', sante,
        borner(sante, 0, 100) <= 25 ? ROUGE : VERT);
      dessinerJauge(d, x + 6 * k, y + 39 * k, largeur - 12 * k, 'KEVLAR ',
        nombre(vitals.armour, 0), BLEU);
    }

    if (!Array.isArray(items) || items.length === 0) return;
    var itemX = d.w / 2 + 120 * k;
    var largeurMax = Math.max(1, d.w - itemX - 8 * k);
    var hauteurLigne = 14 * k;
    var yItem = d.h - 10 * k - (items.length - 1) * hauteurLigne;
    for (var i = 0; i < items.length; i += 1) {
      var item = items[i];
      if (!estObjet(item)) { yItem += hauteurLigne; continue; }
      var contenu = texte(item.key, 64) + ' ' + texte(item.label, 64) +
        ' x' + Math.trunc(nombre(item.count, 0));
      var prep = preparerTexte(d, contenu, largeurMax, 160, 11 * k);
      if (prep) {
        fond(d, itemX - 4 * k, yItem - 10 * k, prep.largeur + 8 * k, 14 * k);
        tracer(d, prep, itemX, yItem, TEXTE);
      }
      yItem += hauteurLigne;
    }
  }

  function dessinerArmes(d, armes) {
    if (!Array.isArray(armes) || armes.length === 0) return;
    var k = d.k;
    var hauteurLigne = 14 * k;
    var y = d.h - 8 * k - (armes.length - 1) * hauteurLigne;
    var largeurMax = Math.max(1, d.w - 20 * k);

    for (var i = 0; i < armes.length; i += 1) {
      var arme = armes[i];
      if (!estObjet(arme)) { y += hauteurLigne; continue; }
      var cle = texte(arme.key, 64);
      var libelle = texte(arme.label, 64);
      var actif = booleen(arme.active);
      var contenu = cle + (cle && libelle ? ' ' : '') + libelle;
      if (actif) {
        contenu += ' ' + Math.trunc(nombre(arme.clip, 0)) + ' / \u221e';
      }
      var prep = preparerTexte(d, contenu, largeurMax, 160, 11 * k);
      if (prep) {
        var x = d.w - 10 * k - prep.largeur;
        fond(d, x - 4 * k, y - 11 * k, prep.largeur + 8 * k, 14 * k);
        if (actif) {
          contour(d, x - 4 * k, y - 11 * k, prep.largeur + 8 * k, 14 * k, VERT,
            Math.max(1, 1.5 * k));
        }
        tracer(d, prep, x, y, actif ? VERT : TEXTE);
      }
      y += hauteurLigne;
    }
  }

  function dessinerClassement(d, classement) {
    var k = d.k;
    var columns = Array.isArray(classement.columns) ? classement.columns : [];
    var rows = Array.isArray(classement.rows) ? classement.rows : [];
    var largeur = Math.min(520 * k, Math.max(60 * k, d.w - 20 * k));
    var x = d.w / 2 - largeur / 2;
    var haut = 60 * k;
    var disponible = Math.max(0, d.h - haut - 10 * k);
    var hauteurLigne = 13 * k;
    var maxLignes = Math.max(0, Math.floor((disponible - 34 * k) / hauteurLigne));
    var nbLignes = Math.min(rows.length, maxLignes);
    var hauteur = 34 * k + nbLignes * hauteurLigne + (nbLignes > 0 ? 4 * k : 0);
    if (hauteur > disponible) hauteur = disponible;
    if (!(hauteur > 0)) return;

    fond(d, x, haut, largeur, hauteur);
    var prepTitre = preparerTexte(d, classement.title || 'CLASSEMENT',
      Math.max(1, largeur - 16 * k), 64, 14 * k);
    if (prepTitre) tracer(d, prepTitre, x + 8 * k, haut + 16 * k, TEXTE);

    var largeurColonne = columns.length > 0 ? (largeur - 16 * k) / columns.length : 0;
    var y = haut + 30 * k;
    for (var c = 0; c < columns.length; c += 1) {
      var prepColonne = preparerTexte(d, columns[c], Math.max(1, largeurColonne - 4 * k),
        64, 11 * k);
      if (prepColonne) {
        tracer(d, prepColonne, x + 8 * k + c * largeurColonne, y, TEXTE_DISCRET);
      }
    }

    y += 4 * k;
    for (var r = 0; r < nbLignes; r += 1) {
      var ligne = rows[r];
      if (!estObjet(ligne)) { y += hauteurLigne; continue; }
      var cells = Array.isArray(ligne.cells) ? ligne.cells : [];
      var teinte = couleur(ligne.color, null);
      for (var i = 0; i < columns.length; i += 1) {
        var prepCellule = preparerTexte(d, cells[i], Math.max(1, largeurColonne - 4 * k),
          64, 11 * k);
        if (prepCellule) {
          tracer(d, prepCellule, x + 8 * k + i * largeurColonne, y,
            i === 0 && teinte ? teinte : TEXTE);
        }
      }
      if (teinte) rectanglePlein(d, x, y - 10 * k, 2 * k, 12 * k, teinte);
      y += hauteurLigne;
    }
  }

  function dessiner(ctx, vue, largeur, hauteur) {
    if (!ctx || typeof ctx.save !== 'function' || typeof ctx.restore !== 'function') return;
    var w = nombre(largeur, 0);
    var h = nombre(hauteur, 0);
    if (!(w > 0) || !(h > 0)) return;
    if (vue === null || typeof vue !== 'object' || Array.isArray(vue)) return;

    var d = { ctx: ctx, w: w, h: h, k: h / 480 };
    ctx.save();
    try {
      if (estObjet(vue.hud)) dessinerHud(d, vue.hud);
      if (Array.isArray(vue.killfeed)) dessinerKillfeed(d, vue.killfeed);
      if (Array.isArray(vue.notifs)) dessinerNotifs(d, vue.notifs);
      if (estObjet(vue.marqueur)) dessinerMarqueur(d, vue.marqueur);
      if (Array.isArray(vue.hits)) dessinerHits(d, vue.hits);
      if (estObjet(vue.medaille)) dessinerMedaille(d, vue.medaille);
      if (estObjet(vue.annonce)) dessinerAnnonce(d, vue.annonce);
      dessinerVitalsEtItems(d, vue.vitals, vue.items);
      if (Array.isArray(vue.weapons)) dessinerArmes(d, vue.weapons);
      if (estObjet(vue.classement)) dessinerClassement(d, vue.classement);
    } finally {
      ctx.restore();
    }
  }

  return { dessiner: dessiner };
});
