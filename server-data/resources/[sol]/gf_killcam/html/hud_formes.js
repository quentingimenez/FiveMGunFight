/* Formes et textes du HUD de la video, en pixels CSS d un ecran 1920x1080.
   Module pur : il ne connait qu un contexte 2D. Les couleurs et les polices
   sont celles de gf_ui/html/style.css. */
(function (racine, fabrique) {
  'use strict';
  var api = fabrique(typeof require === 'function'
    ? require('./nettoyage.js') : racine.GFKillcamNettoyage);
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    racine.GFKillcamHudFormes = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function (N) {
  'use strict';

  /* Jetons de style.css. */
  var C = {
    texte: '#e9eeea', texte2: '#bfc9c2', texte3: '#8d9a91', encre: '#040705',
    accent: '#3dff57', accentLigne: 'rgba(61,255,87,0.45)', accentFaible: 'rgba(61,255,87,0.12)',
    danger: '#ff4d5e', dangerTexte: '#ff7a87', kevlar: '#4ea8ff', surface: '#080d0a',
    ligne: 'rgba(233,238,234,0.1)', ligneForte: 'rgba(233,238,234,0.18)'
  };

  var POLICES = {
    titre: ['italic 800 ', 'px "Saira Condensed", "Arial Narrow", "Segoe UI", sans-serif'],
    texte: ['500 ', 'px "Saira Condensed", "Segoe UI", sans-serif'],
    fin: ['400 ', 'px "Saira Condensed", "Segoe UI", sans-serif'],
    label: ['700 ', 'px "JetBrains Mono", Consolas, "Courier New", monospace']
  };

  function police(nom, taille) {
    return POLICES[nom][0] + taille + POLICES[nom][1];
  }

  function majuscules(valeur) {
    return valeur.toLocaleUpperCase('fr');
  }

  /* Prepare un texte : police, espacement, largeur, coupe a la largeur max.
     style : { p: police, t: taille, e: espacement en em, max: largeur max } */
  function preparer(d, contenu, style) {
    var ctx = d.ctx;
    ctx.font = police(style.p, style.t);
    var espace = (style.e || 0) * style.t;
    if ('letterSpacing' in ctx) ctx.letterSpacing = espace + 'px';
    /* Le HTML reunit les espaces qui se suivent. */
    var valeur = contenu.replace(/[ \t]+/g, ' ');
    var largeur = N.mesurer(ctx, valeur);
    if (style.max && largeur > style.max) {
      var points = Array.from(valeur);
      while (points.length > 0 && largeur > style.max) {
        points.pop();
        valeur = points.join('') + '…';
        largeur = N.mesurer(ctx, valeur);
      }
    }
    var m = ctx.measureText(valeur);
    var haut = m && m.fontBoundingBoxAscent > 0 ? m.fontBoundingBoxAscent : style.t * 1.1;
    var bas = m && m.fontBoundingBoxDescent > 0 ? m.fontBoundingBoxDescent : style.t * 0.35;
    return { v: valeur, l: largeur, s: style, e: espace, haut: haut, bas: bas };
  }

  /* Ecrit un texte prepare dans une ligne CSS : x a gauche, haut de ligne y,
     hauteur de ligne h. ombre : [dx, dy, couleur] ou liste de ces triplets. */
  function ecrire(d, prep, x, y, h, couleur, ombres) {
    if (!prep || prep.v === '') return;
    var ctx = d.ctx;
    ctx.font = police(prep.s.p, prep.s.t);
    if ('letterSpacing' in ctx) ctx.letterSpacing = prep.e + 'px';
    ctx.textAlign = 'left';
    ctx.textBaseline = 'alphabetic';
    var base = y + (h - prep.haut - prep.bas) / 2 + prep.haut;
    (ombres || []).forEach(function (o) {
      ctx.fillStyle = o[2];
      ctx.fillText(prep.v, x + o[0], base + o[1]);
    });
    ctx.fillStyle = couleur;
    ctx.fillText(prep.v, x, base);
  }

  /* Decoupe en lignes de largeur max ; un mot trop long est coupe. */
  function lignes(d, contenu, style, max, nombreMax) {
    var mots = contenu.split(/\s+/).filter(Boolean);
    var sortie = [];
    var courante = '';
    d.ctx.font = police(style.p, style.t);
    if ('letterSpacing' in d.ctx) d.ctx.letterSpacing = (style.e || 0) * style.t + 'px';
    mots.forEach(function (mot) {
      var essai = courante ? courante + ' ' + mot : mot;
      if (courante && N.mesurer(d.ctx, essai) > max) {
        sortie.push(courante);
        courante = mot;
      } else {
        courante = essai;
      }
    });
    if (courante) sortie.push(courante);
    return sortie.slice(0, nombreMax || 4).map(function (l) {
      return preparer(d, l, { p: style.p, t: style.t, e: style.e, max: max });
    });
  }

  function rect(d, x, y, l, h, couleur) {
    if (!(l > 0) || !(h > 0)) return;
    d.ctx.fillStyle = couleur;
    d.ctx.fillRect(x, y, l, h);
  }

  function chemin(d, points) {
    var ctx = d.ctx;
    ctx.beginPath();
    points.forEach(function (p, i) {
      if (i === 0) ctx.moveTo(p[0], p[1]); else ctx.lineTo(p[0], p[1]);
    });
    ctx.closePath();
  }

  function polygone(d, points, couleur) {
    chemin(d, points);
    d.ctx.fillStyle = couleur;
    d.ctx.fill();
  }

  /* Boite avec filets interieurs. f : { h, d, b, g } epaisseurs, couleurs
     { h, d, b, g } ou une seule couleur. points : decoupe facultative. */
  function boite(d, x, y, l, h, fond, f, couleurs, points) {
    var ctx = d.ctx;
    ctx.save();
    if (points) { chemin(d, points); ctx.clip(); }
    rect(d, x, y, l, h, fond);
    var c = typeof couleurs === 'string'
      ? { h: couleurs, d: couleurs, b: couleurs, g: couleurs } : couleurs;
    if (f.h) rect(d, x, y, l, f.h, c.h);
    if (f.b) rect(d, x, y + h - f.b, l, f.b, c.b);
    if (f.g) rect(d, x, y + (f.h || 0), f.g, h - (f.h || 0) - (f.b || 0), c.g);
    if (f.d) rect(d, x + l - f.d, y + (f.h || 0), f.d, h - (f.h || 0) - (f.b || 0), c.d);
    ctx.restore();
  }

  /* Icone SVG (viewBox bw x bh) contenue et centree dans une boite. */
  var traces = {};
  function icone(d, trace, bw, bh, x, y, l, h, couleur) {
    if (typeof Path2D === 'undefined') return;
    var ctx = d.ctx;
    var k = Math.min(l / bw, h / bh);
    if (!traces[trace]) traces[trace] = new Path2D(trace);
    ctx.save();
    ctx.translate(x + (l - bw * k) / 2, y + (h - bh * k) / 2);
    ctx.scale(k, k);
    ctx.fillStyle = couleur;
    ctx.fill(traces[trace]);
    ctx.restore();
  }

  /* Image contenue et centree (object-fit: contain, jamais agrandie). */
  function image(d, img, x, y, l, h) {
    if (!img || !(img.width > 0) || !(img.height > 0)) return false;
    var k = Math.min(1, l / img.width, h / img.height);
    d.ctx.drawImage(img, x + (l - img.width * k) / 2, y + (h - img.height * k) / 2,
      img.width * k, img.height * k);
    return true;
  }

  return {
    C: C,
    majuscules: majuscules,
    preparer: preparer,
    ecrire: ecrire,
    lignes: lignes,
    rect: rect,
    chemin: chemin,
    polygone: polygone,
    boite: boite,
    icone: icone,
    image: image
  };
});
