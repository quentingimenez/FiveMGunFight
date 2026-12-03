/* Panneaux du HUD de la video : kill feed, trefles, notifications, touches,
   medaille, annonce, classement. Copie de gf_ui/html (style.css, app.js), en
   pixels CSS d un ecran 1920x1080. */
(function (racine, fabrique) {
  'use strict';
  var node = typeof require === 'function';
  var api = fabrique(node ? require('./nettoyage.js') : racine.GFKillcamNettoyage,
    node ? require('./hud_formes.js') : racine.GFKillcamHudFormes);
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    racine.GFKillcamHudPanneaux = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function (N, F) {
  'use strict';

  var C = F.C;
  var ARME_KF = 'M1 3h20l1.5-1.5H27V5h-2.2l-.8 1.6h-4.5L18 11.5h-4.2l1-3.4H8.6L7.8 11H4.5l.9-3H1z';
  var CRANE = 'M8 0C3.6 0 0 3.2 0 7.2c0 2.4 1.3 4.5 3.2 5.8V16h2.4v-2h1.6v2h1.6v-2h1.6v2h2.4v-3c1.9-1.3 3.2-3.4 3.2-5.8C16 3.2 12.4 0 8 0zM5 9.6a1.8 1.8 0 110-3.6 1.8 1.8 0 010 3.6zm6 0a1.8 1.8 0 110-3.6 1.8 1.8 0 010 3.6z';
  var FEUILLE = 'M24 24C18.5 19.5 13 14.5 15.5 9.5 17.6 5.4 22.4 5.8 24 9.4 25.6 5.8 30.4 5.4 32.5 9.5 35 14.5 29.5 19.5 24 24z';
  var MULTI = {
    2: ['DOUBLÉ', '#ffd84d'], 3: ['TRIPLÉ', '#ffa23d'], 4: ['QUADRUPLÉ', '#ff6b3d'],
    5: ['QUINTUPLÉ', '#ff3b5c'], 6: ['SEXTUPLÉ', '#e23bff']
  };

  function couleurEquipe(equipe) {
    if (equipe === 'A') return '#ff5a5f';
    if (equipe === 'B') return '#4ea8ff';
    return C.texte;
  }

  function objets(liste) {
    return Array.isArray(liste) ? liste.filter(N.estObjet) : [];
  }

  /* --- Kill feed : « TUEUR [arme] VICTIME », en haut a droite ------------- */

  function killfeed(d, liste) {
    var y = 18;
    objets(liste).slice(0, 6).forEach(function (e) {
      var nom = { p: 'titre', t: 19, max: 220 };
      var tueur = N.texte(e.killer, 64);
      var a = tueur ? F.preparer(d, tueur, nom) : null;
      var v = F.preparer(d, N.texte(e.victim, 64), nom);
      var icone = a ? 32 : 16;
      var l = 1 + 14 + (a ? a.l + 12 : 0) + icone + 12 + v.l + 14 + 3;
      var x = d.W - 24 - l;
      var moi = N.booleen(e.involvesMe);
      var filet = moi ? C.accentLigne : C.ligne;
      F.boite(d, x, y, l, 36, moi ? 'rgba(14,33,18,0.94)' : 'rgba(8,13,10,0.88)',
        { h: 1, b: 1, g: 1, d: 3 },
        { h: filet, b: filet, g: filet, d: moi ? C.accent : C.ligneForte });
      var cx = x + 15;
      if (a) {
        F.ecrire(d, a, cx, y + 8.5, 19, couleurEquipe(e.killerTeam));
        cx += a.l + 12;
        F.icone(d, ARME_KF, 28, 12, cx, y + 11, 32, 14, C.texte);
      } else {
        F.icone(d, CRANE, 16, 16, cx, y + 10, 16, 16, C.texte2);
      }
      F.ecrire(d, v, cx + icone + 12, y + 8.5, 19, couleurEquipe(e.victimTeam));
      y += 40;
    });
  }

  /* --- Pile gauche : trefles, puis notifications -------------------------- */

  function trefles(notif) {
    var n = notif.clovers;
    return typeof n === 'number' && Math.floor(n) === n && n >= 1 && n <= 1000000;
  }

  function logoTrefle(d, x, y) {
    F.boite(d, x, y, 42, 42, C.accentFaible, { h: 1, b: 1, g: 1, d: 1 }, C.accentLigne);
    if (typeof Path2D === 'undefined') return;
    var ctx = d.ctx;
    var feuille = new Path2D(FEUILLE);
    ctx.save();
    ctx.translate(x + 4, y + 4);
    ctx.scale(34 / 48, 34 / 48);
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.lineWidth = 3.2;
    ctx.strokeStyle = C.accent;
    ctx.stroke(new Path2D('M25 25c3 5 6.5 9.5 12 13.5'));
    [45, 135, 225, 315].forEach(function (angle) {
      ctx.save();
      ctx.translate(24, 24);
      ctx.rotate(angle * Math.PI / 180);
      ctx.translate(-24, -24);
      ctx.fillStyle = C.accent;
      ctx.fill(feuille);
      ctx.lineWidth = 1.6;
      ctx.strokeStyle = C.surface;
      ctx.stroke(feuille);
      ctx.lineWidth = 1.2;
      ctx.strokeStyle = 'rgba(4,7,5,0.45)';
      ctx.stroke(new Path2D('M24 22.5V11'));
      ctx.restore();
    });
    ctx.restore();
  }

  function carteTrefles(d, notif, x, y) {
    var montant = F.preparer(d, '+' + String(notif.clovers).replace(/\B(?=(\d{3})+(?!\d))/g, ' '),
      { p: 'titre', t: 28 });
    var unite = F.preparer(d, notif.clovers > 1 ? 'TRÈFLES' : 'TRÈFLE', { p: 'label', t: 10, e: 0.14 });
    var motif = N.texte(notif.reason, 80) || N.texte(notif.text, 80);
    var prepMotif = motif ? F.preparer(d, motif, { p: 'texte', t: 13 }) : null;
    var m = N.nombre(notif.mult, 0);
    var mult = m > 1
      ? F.preparer(d, 'x' + String(Math.round(m * 100) / 100).replace('.', ','), { p: 'label', t: 11 }) : null;
    var lMotif = (prepMotif ? prepMotif.l : 0) + (prepMotif && mult ? 6 : 0) + (mult ? mult.l + 12 : 0);
    var hMotif = prepMotif || mult ? 19.5 : 0;
    var hCorps = 26.6 + 2 + hMotif;
    var h = Math.max(hCorps, 42) + 14;
    var l = 3 + 6 + 42 + 10 + Math.max(montant.l + 6 + unite.l, lMotif) + 14 + 1;
    F.boite(d, x, y, l, h, 'rgba(8,13,10,0.94)', { h: 1, b: 1, g: 3, d: 1 },
      { h: C.accentLigne, b: C.accentLigne, d: C.accentLigne, g: C.accent });
    logoTrefle(d, x + 9, y + (h - 42) / 2);
    var tx = x + 61;
    var ty = y + (h - hCorps) / 2;
    F.ecrire(d, montant, tx, ty, 26.6, C.accent);
    F.ecrire(d, unite, tx + montant.l + 6, ty + 8, 15, C.texte);
    if (prepMotif) F.ecrire(d, prepMotif, tx, ty + 28.6, 19.5, C.texte2);
    if (mult) {
      var mx = tx + (prepMotif ? prepMotif.l + 6 : 0);
      F.rect(d, mx, ty + 29.3, mult.l + 12, 18, C.accentFaible);
      F.ecrire(d, mult, mx + 6, ty + 29.3, 18, C.accent);
    }
    return h;
  }

  function carteNotif(d, notif, x, y) {
    var niveau = notif.level === 'success' ? [C.accent, C.accent]
      : notif.level === 'error' ? [C.danger, C.dangerTexte] : [C.texte2, C.texte3];
    var titre = F.preparer(d, F.majuscules(N.texte(notif.title, 64) || 'GUNFIGHT'),
      { p: 'label', t: 10, e: 0.14, max: 272 });
    var corps = F.lignes(d, N.texte(notif.text, 160), { p: 'texte', t: 15 }, 272, 6);
    if (!corps.length) return 0;
    /* Sur plusieurs lignes, la boite prend toute sa largeur (300). */
    var l = corps.length > 1 ? 300
      : Math.max(titre.l, corps[0].l) + 28;
    var h = 2 + 7 + 15 + 2 + 19.5 * corps.length + 8;
    F.boite(d, x, y, l, h, 'rgba(8,13,10,0.92)', { h: 1, b: 1, g: 3, d: 1 },
      { h: C.ligne, b: C.ligne, d: C.ligne, g: niveau[0] });
    F.ecrire(d, titre, x + 15, y + 8, 15, niveau[1]);
    corps.forEach(function (c, i) {
      F.ecrire(d, c, x + 15, y + 25 + 19.5 * i, 19.5, C.texte);
    });
    return h;
  }

  function pile(d, notifs) {
    var y = 0.34 * d.H;
    var liste = objets(notifs);
    var cartes = liste.filter(trefles).reverse().slice(0, 3);
    var textes = liste.filter(function (n) { return !trefles(n); }).slice(-5);
    cartes.forEach(function (n) { y += carteTrefles(d, n, 24, y) + 6; });
    textes.forEach(function (n) {
      var h = carteNotif(d, n, 24, y);
      if (h) y += h + 6;
    });
  }

  /* --- Touches ------------------------------------------------------------ */

  function marqueur(d, m) {
    var ctx = d.ctx;
    var fatal = N.booleen(m.fatal);
    var l = fatal ? 12 : 9;
    var x = d.W / 2 - 14;
    var y = d.H / 2 - 14;
    [[l / 2, 5, 45], [28 - l / 2, 5, -45], [l / 2, 23, -45], [28 - l / 2, 23, 45]].forEach(function (t) {
      ctx.save();
      ctx.translate(x + t[0], y + t[1]);
      ctx.rotate(t[2] * Math.PI / 180);
      F.rect(d, -l / 2, 0, l, 2, 'rgba(4,7,5,0.9)');
      F.rect(d, -l / 2, -1, l, 2, fatal ? C.danger : C.texte);
      ctx.restore();
    });
  }

  /* Chiffres de degats : empiles vers le haut, le plus recent en bas. */
  function degats(d, liste) {
    var y = d.H / 2 - 12;
    objets(liste).forEach(function (h) {
      var n = N.nombre(h.damage, 0);
      if (!(n > 0)) return;
      var fatal = N.booleen(h.fatal);
      var t = fatal ? 28 : 22;
      y -= t + 2;
      if (y < 60) return;
      F.ecrire(d, F.preparer(d, String(Math.round(n)), { p: 'titre', t: t }), d.W / 2 + 30, y, t,
        fatal ? C.danger : C.texte, [[0, 2, 'rgba(4,7,5,0.85)']]);
    });
  }

  function medaille(d, m) {
    var n = Math.floor(N.nombre(m.count, 1));
    var multi = n >= 7 ? ['INARRÊTABLE ×' + n, '#b13bff'] : MULTI[n];
    var t = multi ? 40 : 24;
    var y = 0.62 * d.H;
    var titre = F.preparer(d, multi ? multi[0] : 'ÉLIMINÉ', { p: 'titre', t: t });
    F.ecrire(d, titre, (d.W - titre.l) / 2, y, t, multi ? multi[1] : '#ffffff', [[0, 3, 'rgba(4,7,5,0.8)']]);
    var victime = N.texte(m.victim, 64);
    if (!victime) return;
    var sous = F.preparer(d, '✖ ' + F.majuscules(victime), { p: 'label', t: 11, e: 0.22 });
    F.ecrire(d, sous, (d.W - sous.l) / 2, y + t + 4, 16.5, C.texte2, [[0, 2, 'rgba(4,7,5,0.9)']]);
  }

  /* --- Annonce : bandeau hexagonal ---------------------------------------- */

  function annonce(d, a) {
    var titre = F.lignes(d, F.majuscules(N.texte(a.title, 64)), { p: 'titre', t: 76 }, 972, 3);
    var sous = F.lignes(d, N.texte(a.subtitle, 160), { p: 'texte', t: 22 }, 972, 3);
    if (!titre.length && !sous.length) return;
    var large = titre.concat(sous).reduce(function (m, c) { return Math.max(m, c.l); }, 0);
    var l = Math.min(1100, Math.max(640, large + 128));
    var h = 22 + 72.2 * titre.length + (sous.length ? 10 + 28.6 * sous.length : 0) + 24;
    var x = (d.W - l) / 2;
    var y = 0.3 * d.H - h / 2;
    F.polygone(d, [[x + 28, y], [x + l - 28, y], [x + l, y + h / 2], [x + l - 28, y + h],
      [x + 28, y + h], [x, y + h / 2]], 'rgba(4,7,5,0.86)');
    F.rect(d, x + 28, y, l - 56, 3, C.accent);
    F.rect(d, x + 28, y + h - 3, l - 56, 3, C.accent);
    var ty = y + 22;
    titre.forEach(function (c) { F.ecrire(d, c, (d.W - c.l) / 2, ty, 72.2, C.texte); ty += 72.2; });
    ty += 10;
    sous.forEach(function (c) { F.ecrire(d, c, (d.W - c.l) / 2, ty, 28.6, C.texte2); ty += 28.6; });
  }

  /* --- Classement --------------------------------------------------------- */

  function classement(d, t) {
    var ctx = d.ctx;
    var colonnes = Array.isArray(t.columns) ? t.columns : [];
    var rangs = objets(t.rows);
    var nb = rangs.reduce(function (m, r) {
      return Math.max(m, Array.isArray(r.cells) ? r.cells.length : 0);
    }, colonnes.length);
    var entetes = [];
    var largeurs = [];
    var i;
    for (i = 0; i < nb; i += 1) {
      entetes.push(F.preparer(d, F.majuscules(N.texte(colonnes[i], 64)), { p: 'label', t: 10, e: 0.14 }));
      largeurs.push(entetes[i].l + 24 + (i === 0 ? 2 : 0));
    }
    var cellules = rangs.map(function (r) {
      var c = Array.isArray(r.cells) ? r.cells : [];
      return largeurs.map(function (_, j) {
        var prep = F.preparer(d, N.texte(c[j], 64), { p: 'fin', t: 12, max: 320 });
        largeurs[j] = Math.max(largeurs[j], prep.l + 24 + (j === 0 ? 2 : 0));
        return prep;
      });
    });
    var total = largeurs.reduce(function (s, v) { return s + v; }, 0);
    var interieur = Math.min(d.W - 100, Math.max(510, total));
    var reste = total > 0 ? interieur / total : 1;
    largeurs = largeurs.map(function (v) { return v * reste; });
    var hTable = (nb ? 32 : 0) + 35 * rangs.length;
    var h = Math.min(0.8 * d.H, 50 + 58 + hTable + (rangs.length ? 0 : 30));
    var l = interieur + 50;
    var x = (d.W - l) / 2;
    var y = (d.H - h) / 2;
    F.boite(d, x, y, l, h, 'rgba(8,13,10,0.94)', { h: 1, b: 1, g: 1, d: 1 }, C.ligne);
    ctx.save();
    F.chemin(d, [[x, y], [x + l, y], [x + l, y + h], [x, y + h]]);
    ctx.clip();
    var cx = x + 25;
    var cy = y + 25;
    F.ecrire(d, F.preparer(d, F.majuscules(N.texte(t.title, 64) || 'Classement'),
      { p: 'titre', t: 28, max: interieur }), cx, cy, 42, C.texte);
    cy += 58;
    function rangee(preps, hauteur, filet, couleurDe) {
      var px = cx;
      preps.forEach(function (p, j) {
        F.ecrire(d, p, px + 12 + (j === 0 ? 2 : 0), cy + 8, hauteur - 17, couleurDe(j));
        px += largeurs[j];
      });
      F.rect(d, cx, cy + hauteur - 1, interieur, 1, filet);
      cy += hauteur;
    }
    if (nb) rangee(entetes, 32, C.ligneForte, function () { return C.texte3; });
    cellules.forEach(function (preps, r) {
      if (cy + 35 > y + h) return;
      var teinte = N.couleur(rangs[r].color, null);
      if (teinte) F.rect(d, cx, cy, 2, 35, teinte);
      rangee(preps, 35, C.ligne, function (j) { return j === 0 ? C.texte : C.texte2; });
    });
    if (!rangs.length) {
      F.ecrire(d, F.preparer(d, 'Rejoins un mode depuis le lobby (bouton JOUER)', { p: 'fin', t: 12 }),
        cx, cy + 12, 18, C.texte3);
    }
    ctx.restore();
  }

  return {
    killfeed: killfeed,
    pile: pile,
    marqueur: marqueur,
    degats: degats,
    medaille: medaille,
    annonce: annonce,
    classement: classement
  };
});
