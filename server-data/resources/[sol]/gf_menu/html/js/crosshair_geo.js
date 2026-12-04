/* Crosshair : réglages bornés et formes à dessiner. Module pur, testé sous
   Node (tests/js/crosshair_geo.test.js) et exposé au navigateur.
   Les formes sont des rectangles centrés en (x, y), en pixels d'un écran de
   référence 1080p, le centre de l'écran en (0, 0). La page les dessine dans
   l'aperçu et les envoie au client Lua (crosshair.lua), qui les dessine en jeu
   sans refaire ce calcul. */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module === 'object' && module && module.exports) {
    module.exports = api;
  } else {
    root.GFCrosshairGeo = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  // Bornes [min, max] des réglages, en pixels 1080p (opacité de 0 à 1).
  var BORNES = Object.freeze({
    longueur: [0, 20],
    epaisseur: [1, 10],
    ecart: [0, 20],
    taille: [1, 10],
    contour: [1, 4],
    opacite: [0, 1],
  });

  var DEFAUT = Object.freeze({
    couleur: '#3dff57',
    contour: { actif: true, epaisseur: 1, opacite: 0.5 },
    point: { actif: false, taille: 2, opacite: 1 },
    interieur: { actif: true, longueur: 6, epaisseur: 2, ecart: 3, opacite: 1 },
    exterieur: { actif: false, longueur: 2, epaisseur: 2, ecart: 10, opacite: 0.35 },
  });

  // Point (1) + 2 × 4 branches = 9 formes, chacune avec son contour.
  var MAX_RECTS = 18;

  function objet(valeur) {
    return valeur && typeof valeur === 'object' ? valeur : {};
  }

  function borne(valeur, limites, defaut, decimales) {
    var nombre = Number(valeur);
    if (valeur === null || valeur === '' || !Number.isFinite(nombre)) return defaut;
    nombre = Math.min(limites[1], Math.max(limites[0], nombre));
    var pas = decimales ? 100 : 1;
    return Math.round(nombre * pas) / pas;
  }

  function actif(valeur, defaut) {
    return typeof valeur === 'boolean' ? valeur : defaut;
  }

  function normaliser(reglages) {
    var c = objet(reglages);
    var contour = objet(c.contour);
    var point = objet(c.point);
    var d = DEFAUT;
    function lignes(source, def) {
      var l = objet(source);
      return {
        actif: actif(l.actif, def.actif),
        longueur: borne(l.longueur, BORNES.longueur, def.longueur),
        epaisseur: borne(l.epaisseur, BORNES.epaisseur, def.epaisseur),
        ecart: borne(l.ecart, BORNES.ecart, def.ecart),
        opacite: borne(l.opacite, BORNES.opacite, def.opacite, true),
      };
    }
    return {
      couleur: typeof c.couleur === 'string' && /^#[0-9a-fA-F]{6}$/.test(c.couleur)
        ? c.couleur.toLowerCase() : d.couleur,
      contour: {
        actif: actif(contour.actif, d.contour.actif),
        epaisseur: borne(contour.epaisseur, BORNES.contour, d.contour.epaisseur),
        opacite: borne(contour.opacite, BORNES.opacite, d.contour.opacite, true),
      },
      point: {
        actif: point.actif === true,
        taille: borne(point.taille, BORNES.taille, d.point.taille),
        opacite: borne(point.opacite, BORNES.opacite, d.point.opacite, true),
      },
      interieur: lignes(c.interieur, d.interieur),
      exterieur: lignes(c.exterieur, d.exterieur),
    };
  }

  function rgb(hex) {
    return [1, 3, 5].map(function (i) { return parseInt(hex.substr(i, 2), 16); });
  }

  function alpha(opacite) {
    return Math.round(Math.min(1, Math.max(0, opacite)) * 255);
  }

  function rectangles(reglages) {
    var c = normaliser(reglages);
    var formes = [];
    if (c.point.actif) {
      formes.push({ x: 0, y: 0, w: c.point.taille, h: c.point.taille, opacite: c.point.opacite });
    }
    [c.interieur, c.exterieur].forEach(function (l) {
      if (!l.actif || l.longueur <= 0) return;
      var centre = l.ecart + l.longueur / 2;
      formes.push({ x: centre, y: 0, w: l.longueur, h: l.epaisseur, opacite: l.opacite });
      formes.push({ x: -centre, y: 0, w: l.longueur, h: l.epaisseur, opacite: l.opacite });
      formes.push({ x: 0, y: centre, w: l.epaisseur, h: l.longueur, opacite: l.opacite });
      formes.push({ x: 0, y: -centre, w: l.epaisseur, h: l.longueur, opacite: l.opacite });
    });
    var couleur = rgb(c.couleur);
    var sortie = [];
    if (c.contour.actif) {
      var o = c.contour.epaisseur;
      formes.forEach(function (f) {
        sortie.push({ x: f.x, y: f.y, w: f.w + 2 * o, h: f.h + 2 * o, r: 0, g: 0, b: 0,
          a: alpha(c.contour.opacite * f.opacite) });
      });
    }
    formes.forEach(function (f) {
      sortie.push({ x: f.x, y: f.y, w: f.w, h: f.h, r: couleur[0], g: couleur[1], b: couleur[2],
        a: alpha(f.opacite) });
    });
    return sortie.slice(0, MAX_RECTS);
  }

  return Object.freeze({
    BORNES: BORNES,
    DEFAUT: DEFAUT,
    MAX_RECTS: MAX_RECTS,
    normaliser: normaliser,
    rectangles: rectangles,
  });
});
