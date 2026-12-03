/* HUD de la video : copie du HUD du jeu (gf_ui/html) sur un contexte 2D.
   Tout est dessine en pixels CSS d un ecran 1920x1080, puis mis a l echelle
   de la video. Module pur, sans DOM ; aucune entree hostile ne doit lever. */
(function (racine, fabrique) {
  'use strict';
  var node = typeof require === 'function';
  var api = fabrique(node ? require('./nettoyage.js') : racine.GFKillcamNettoyage,
    node ? require('./hud_formes.js') : racine.GFKillcamHudFormes,
    node ? require('./hud_panneaux.js') : racine.GFKillcamHudPanneaux);
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    racine.GFKillcamHudDessin = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function (N, F, P) {
  'use strict';

  var C = F.C;
  var REPERE = 1080;             /* hauteur de reference des tailles CSS */
  var CROIX = 'M4.5 0h3v4.5H12v3H7.5V12h-3V7.5H0v-3h4.5z';
  var BOUCLIER = 'M6 0l6 2.2v4.6c0 3.4-2.5 6.1-6 7.2C2.5 12.9 0 10.2 0 6.8V2.2z';
  var OBJETS = {
    bandage: ['M8.5 1.5h7v7h7v7h-7v7h-7v-7h-7v-7h7z', 24, 24],
    kevlar: [BOUCLIER, 12, 14]
  };
  var ARME = 'M2 9h17l2-2h7v3h-3l-1 2h-4l-2 6h-4l1-4H9l-1 3H5l1-3H2z';
  var CONTOUR_NOIR = [[-1, -1, '#000'], [1, -1, '#000'], [-1, 1, '#000'], [1, 1, '#000'],
    [0, 2, 'rgba(0,0,0,0.9)']];

  function chrono(valeur) {
    if (typeof valeur !== 'number' || !isFinite(valeur)) return null;
    var total = Math.max(0, Math.floor(valeur));
    var s = total % 60;
    return Math.floor(total / 60) + ':' + (s < 10 ? '0' : '') + s;
  }

  /* --- Bandeau de score --------------------------------------------------- */

  function cote(d, side, x, y, gauche) {
    var points = gauche
      ? [[x + 14, y], [x + 300, y], [x + 300, y + 78], [x, y + 78]]
      : [[x, y], [x + 286, y], [x + 300, y + 78], [x, y + 78]];
    var teinte = N.couleur(side.color, C.texte3);
    F.boite(d, x, y, 300, 78, 'rgba(8,13,10,0.9)',
      { h: 1, b: 1, g: gauche ? 1 : 0, d: gauche ? 0 : 1 }, C.ligne, points);
    var xv = gauche ? x + 218 : x;
    F.rect(d, xv, y + 1, 82, 76, teinte);
    var valeur = F.preparer(d, N.texte(side.value, 64), { p: 'titre', t: 52, max: 80 });
    F.ecrire(d, valeur, xv + (82 - valeur.l) / 2, y + 13, 52, C.encre);

    var centre = gauche ? x + 1 + 22 + 183 / 2 : x + 82 + 12 + 183 / 2;
    var label = F.preparer(d, F.majuscules(N.texte(side.label, 64)), { p: 'titre', t: 20, max: 183 });
    var sous = F.preparer(d, N.texte(side.sub, 64), { p: 'texte', t: 16, max: 183 });
    var h = 22 + 3 + (sous.v ? 19.2 : 0);
    var haut = y + (78 - h) / 2;
    F.ecrire(d, label, centre - label.l / 2, haut, 22, C.texte);
    F.ecrire(d, sous, centre - sous.l / 2, haut + 25, 19.2, C.texte2);
  }

  function bandeau(d, hud) {
    var y = 18;
    var titre = F.preparer(d, F.majuscules(N.texte(hud.title, 64)), { p: 'label', t: 12, e: 0.12, max: 320 });
    var valeur = chrono(hud.timer);
    var temps = valeur === null ? null : F.preparer(d, valeur, { p: 'titre', t: 48 });
    var l = Math.max(196, Math.max(titre.l, temps ? temps.l : 0) + 58);
    var gauche = N.estObjet(hud.left) ? hud.left : null;
    var droite = N.estObjet(hud.right) ? hud.right : null;
    var total = l + (gauche ? 300 : 0) + (droite ? 300 : 0);
    var x = (d.W - total) / 2;
    var xc = x + (gauche ? 300 : 0);

    if (gauche) cote(d, gauche, x, y, true);
    F.boite(d, xc, y, l, 78, 'rgba(4,7,5,0.94)', { h: 1, b: 3, g: 1, d: 1 },
      { h: C.ligneForte, g: C.ligneForte, d: C.ligneForte, b: C.accent });
    F.ecrire(d, titre, xc + (l - titre.l) / 2, y + 9, 18, C.texte2);
    if (temps) {
      F.ecrire(d, temps, xc + (l - temps.l) / 2, y + 27, 48, hud.timer <= 10 ? C.danger : C.texte);
    }
    if (droite) cote(d, droite, xc + l, y, false);

    /* Ligne de contexte : sous-titre, puis badge du role. */
    var sousTexte = N.texte(hud.subtitle, 160);
    var sous = sousTexte ? F.preparer(d, sousTexte, { p: 'texte', t: 16, max: 900 }) : null;
    var b = N.estObjet(hud.badge) ? hud.badge : {};
    var badgeTexte = F.majuscules(N.texte(b.text, 64));
    var badge = badgeTexte ? F.preparer(d, badgeTexte, { p: 'label', t: 12, e: 0.12, max: 400 }) : null;
    var ls = sous ? sous.l + 28 : 0;
    var lb = badge ? badge.l + 28 : 0;
    var px = (d.W - ls - lb - (sous && badge ? 8 : 0)) / 2;
    var py = y + 84;
    if (sous) {
      F.rect(d, px, py, ls, 26.4, 'rgba(4,7,5,0.8)');
      F.ecrire(d, sous, px + 14, py + 2, 22.4, C.texte);
      px += ls + 8;
    }
    if (badge) {
      F.polygone(d, [[px + 6, py], [px + lb, py], [px + lb - 6, py + 26], [px, py + 26]],
        N.couleur(b.color, C.texte));
      F.ecrire(d, badge, px + 14, py, 26, C.encre);
    }
  }

  /* --- Vie, kevlar, objets de soin ---------------------------------------- */

  function barre(d, x, y, h, valeur, teinte) {
    var ctx = d.ctx;
    var l = 310;
    ctx.save();
    ctx.translate(x + l / 2, y + h / 2);
    ctx.transform(1, 0, Math.tan(-20 * Math.PI / 180), 1, 0, 0);
    for (var i = 0; i < 10; i += 1) {
      var debut = i * l / 10;
      var large = l / 10 - 3;
      var plein = Math.max(0, Math.min(large, valeur / 100 * l - debut));
      F.rect(d, debut - l / 2, -h / 2, large, h, 'rgba(233,238,234,0.12)');
      F.rect(d, debut - l / 2, -h / 2, plein, h, teinte);
    }
    ctx.restore();
  }

  function jauge(d, o) {
    var ctx = d.ctx;
    var v = Math.round(N.borner(N.nombre(o.valeur, 0), 0, 100));
    var bas = o.vie && v <= 25;
    var teinte = o.vie ? (bas ? C.danger : C.accent) : C.kevlar;
    var y = o.y + (o.h - 32) / 2;
    ctx.save();
    if (v === 0) ctx.globalAlpha = 0.45;
    F.rect(d, o.x, y, 32, 32, teinte);
    F.icone(d, o.vie ? CROIX : BOUCLIER, 12, o.vie ? 12 : 14, o.x + 8.5, y + 8.5, 15, 15, C.encre);
    var t = o.vie ? 40 : 32;
    var prep = F.preparer(d, String(v), { p: 'titre', t: t });
    F.ecrire(d, prep, o.x + 106 - prep.l, o.y + (o.h - t * 0.9) / 2, t * 0.9, bas ? C.danger : C.texte);
    ctx.restore();
    var hb = o.vie ? 14 : 10;
    var yc = o.y + (o.h - 16 - hb) / 2;
    F.ecrire(d, F.preparer(d, o.vie ? 'VIE' : 'KEVLAR', { p: 'label', t: 11, e: 0.16 }),
      o.x + 120, yc, 11, C.texte2);
    barre(d, o.x + 118, yc + 16, hb, v, teinte);
  }

  function objet(d, item, x, y) {
    var ctx = d.ctx;
    var n = Math.max(0, Math.trunc(N.nombre(item.count, 0)));
    var vide = n === 0;
    var id = N.texte(item.id, 64);
    var teinte = id === 'kevlar' ? C.kevlar : C.accent;
    F.boite(d, x, y, 84, 104, 'rgba(8,13,10,0.84)', { h: 1, b: 3, g: 1, d: 1 },
      { h: C.ligne, g: C.ligne, d: C.ligne, b: vide ? C.ligneForte : teinte });
    var touche = F.preparer(d, N.texte(item.key, 8), { p: 'label', t: 12, max: 60 });
    var lt = Math.max(20, touche.l + 8);
    F.rect(d, x + 6, y + 6, lt, 20, C.texte);
    F.ecrire(d, touche, x + 6 + (lt - touche.l) / 2, y + 6, 20, C.encre);
    ctx.save();
    if (vide) ctx.globalAlpha = 0.4;
    var trace = Object.prototype.hasOwnProperty.call(OBJETS, id) ? OBJETS[id] : null;
    if (trace) F.icone(d, trace[0], trace[1], trace[2], x + 27, y + 15.5, 30, 30, teinte);
    var label = F.preparer(d, F.majuscules(N.texte(item.label, 64)), { p: 'label', t: 10, e: 0.12, max: 80 });
    F.ecrire(d, label, x + (84 - label.l) / 2, y + 79, 15, C.texte2);
    ctx.restore();
    var compte = F.preparer(d, '×' + n, { p: 'titre', t: 24, max: 80 });
    F.ecrire(d, compte, x + (84 - compte.l) / 2, y + 52, 24, vide ? C.dangerTexte : C.texte, CONTOUR_NOIR);
  }

  function vitals(d, v, items) {
    var liste = Array.isArray(items) ? items.filter(N.estObjet).slice(0, 6) : [];
    var l = 460 + liste.length * 90;
    var x = (d.W - l) / 2;
    var y = d.H - 48 - 104;
    F.boite(d, x, y, 460, 104, 'rgba(8,13,10,0.84)', { h: 1, b: 1, g: 1, d: 1 }, C.ligne,
      [[x + 12, y], [x + 460, y], [x + 460, y + 92], [x + 448, y + 104], [x, y + 104], [x, y + 12]]);
    jauge(d, { x: x + 13, y: y + 13, h: 36, valeur: v.health, vie: true });
    jauge(d, { x: x + 13, y: y + 57, h: 32, valeur: v.armour, vie: false });
    liste.forEach(function (item, i) { objet(d, item, x + 466 + i * 90, y); });
  }

  /* --- Armes -------------------------------------------------------------- */

  function cercle(d, x, y, taille, filet, fond, halo) {
    var ctx = d.ctx;
    var cx = x + taille / 2;
    var cy = y + taille / 2;
    if (halo) {
      /* Halo exterieur seulement : le disque lui-meme est exclu. */
      ctx.save();
      ctx.beginPath();
      ctx.rect(x - 60, y - 60, taille + 120, taille + 120);
      ctx.arc(cx, cy, taille / 2, 0, 2 * Math.PI);
      ctx.clip('evenodd');
      ctx.shadowColor = 'rgba(61,255,87,0.35)';
      ctx.shadowBlur = 24 * d.k;
      ctx.beginPath();
      ctx.arc(cx, cy, taille / 2, 0, 2 * Math.PI);
      ctx.fillStyle = C.encre;
      ctx.fill();
      ctx.restore();
    }
    ctx.beginPath();
    ctx.arc(cx, cy, taille / 2, 0, 2 * Math.PI);
    ctx.fillStyle = fond;
    ctx.fill();
    ctx.beginPath();
    ctx.arc(cx, cy, taille / 2 - 1, 0, 2 * Math.PI);
    ctx.lineWidth = 2;
    ctx.strokeStyle = filet;
    ctx.stroke();
  }

  function arme(d, a, x, photos) {
    var ctx = d.ctx;
    var actif = N.booleen(a.active);
    var t = actif ? 160 : 72;
    var y = d.H - 40 - (actif ? 0 : 16) - t;
    ctx.save();
    if (!actif) ctx.globalAlpha = 0.85;
    cercle(d, x, y, t, actif ? C.accent : C.ligneForte, 'rgba(8,13,10,0.72)', actif);
    var lp = actif ? 128 : 56;
    var hp = actif ? 72 : 36;
    var xp = x + (t - lp) / 2;
    var yp = y + (actif ? 24 : 18);
    var photo = null;
    try { photo = photos ? photos(N.texte(a.name, 64)) : null; } catch (e) { photo = null; }
    if (!F.image(d, photo, xp, yp, lp, hp)) F.icone(d, ARME, 30, 20, xp, yp, lp, hp, C.texte);
    if (actif) {
      var clip = Math.max(0, Math.trunc(N.nombre(a.clip, 0)));
      var max = N.nombre(a.clipMax, 0);
      var bas = clip === 0 || (max > 0 && clip <= Math.ceil(max * 0.25));
      var ombre = [[0, 2, 'rgba(4,7,5,0.9)']];
      var n = F.preparer(d, String(clip), { p: 'titre', t: 40 });
      var inf = F.preparer(d, '/ ∞', { p: 'titre', t: 16 });
      var xa = x + (t - n.l - 4 - inf.l) / 2;
      F.ecrire(d, n, xa, y + 100, 36, bas ? C.danger : C.texte, ombre);
      F.ecrire(d, inf, xa + n.l + 4, y + 112, 24, C.texte3, ombre);
    }
    var touche = F.preparer(d, N.texte(a.key, 8), { p: 'label', t: 10, max: 60 });
    var lt = Math.max(20, touche.l + (actif ? 8 : 10));
    var kx = x + (actif ? 10 : -6);
    var ky = y + (actif ? 10 : -6);
    if (actif) F.rect(d, kx, ky, lt, 20, C.accent);
    else F.boite(d, kx, ky, lt, 20, 'rgba(8,13,10,0.94)', { h: 1, b: 1, g: 1, d: 1 }, C.ligneForte);
    F.ecrire(d, touche, kx + (lt - touche.l) / 2, ky, 20, actif ? C.encre : C.texte);
    ctx.restore();
  }

  function armes(d, liste, photos) {
    var objets = liste.filter(N.estObjet).slice(0, 8);
    var ordre = objets.filter(function (a) { return !a.active; })
      .concat(objets.filter(function (a) { return a.active; }));
    var x = d.W - 40;
    for (var i = ordre.length - 1; i >= 0; i -= 1) {
      x -= ordre[i].active ? 160 : 72;
      arme(d, ordre[i], x, photos);
      x -= 16;
    }
  }

  /* photos (facultatif) : nom d arme -> image dessinable, ou null. */
  function dessiner(ctx, vue, largeur, hauteur, photos) {
    if (!ctx || typeof ctx.save !== 'function' || typeof ctx.restore !== 'function') return;
    var w = N.nombre(largeur, 0);
    var h = N.nombre(hauteur, 0);
    if (!(w > 0) || !(h > 0) || !N.estObjet(vue)) return;
    var k = h / REPERE;
    var d = { ctx: ctx, W: w / k, H: REPERE, k: k };
    var lire = typeof photos === 'function' ? photos : null;
    ctx.save();
    try {
      ctx.scale(k, k);
      /* Crenage autour des espaces, comme la page du jeu. */
      if ('textRendering' in ctx) ctx.textRendering = 'optimizeLegibility';
      if (N.estObjet(vue.hud)) bandeau(d, vue.hud);
      P.killfeed(d, vue.killfeed);
      P.pile(d, vue.notifs);
      if (N.estObjet(vue.marqueur)) P.marqueur(d, vue.marqueur);
      P.degats(d, vue.hits);
      if (N.estObjet(vue.medaille)) P.medaille(d, vue.medaille);
      if (N.estObjet(vue.vitals)) vitals(d, vue.vitals, vue.items);
      if (Array.isArray(vue.weapons)) armes(d, vue.weapons, lire);
      if (N.estObjet(vue.annonce)) P.annonce(d, vue.annonce);
      if (N.estObjet(vue.classement)) P.classement(d, vue.classement);
    } finally {
      ctx.restore();
    }
  }

  return { dessiner: dessiner };
});
