/* Nettoyage des donnees affichees dans la video : module pur, sans DOM,
   partage par hud_etat.js, hud_dessin.js et timecode.js. Aucune entree
   hostile (Symbol, Proxy, objet circulaire) ne doit lever. */
(function (racine, fabrique) {
  'use strict';
  var api = fabrique();
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    racine.GFKillcamNettoyage = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  var CONTROLES = /[\u0000-\u001f\u007f-\u009f]/g;
  var COULEUR_HEX = /^#[0-9a-fA-F]{3,8}$/;

  /* Chaine sure : String peut lever sur un objet sans toString exploitable
     ou sur un Proxy hostile ; on rend alors une chaine vide. */
  function chaineSure(valeur) {
    if (typeof valeur === 'string') return valeur;
    if (valeur === null || valeur === undefined) return '';
    try {
      return String(valeur);
    } catch (e) {
      return '';
    }
  }

  /* Texte nettoye : sans caracteres de controle, tronque par points de code
     pour ne jamais couper une paire de substitution. */
  function texte(valeur, maximum) {
    var sortie = chaineSure(valeur).replace(CONTROLES, '');
    if (sortie.length > maximum) {
      var points = Array.from(sortie);
      if (points.length > maximum) sortie = points.slice(0, maximum).join('');
    }
    return sortie;
  }

  /* Nombre fini, sinon la valeur de repli. Number leve sur Symbol. */
  function nombre(valeur, defaut) {
    try {
      var n = Number(valeur);
      return isFinite(n) ? n : defaut;
    } catch (e) {
      return defaut;
    }
  }

  function borner(valeur, minimum, maximum) {
    if (!isFinite(valeur)) return minimum;
    if (valeur < minimum) return minimum;
    if (valeur > maximum) return maximum;
    return valeur;
  }

  /* Couleur de confiance : uniquement #rgb a #rrggbbaa, sinon le defaut. */
  function couleur(valeur, defaut) {
    if (typeof valeur === 'string' && COULEUR_HEX.test(valeur)) return valeur;
    return defaut === undefined ? null : defaut;
  }

  function estObjet(valeur) {
    return valeur !== null && typeof valeur === 'object' && !Array.isArray(valeur);
  }

  function booleen(valeur) {
    return valeur ? true : false;
  }

  /* Largeur d un texte sur un contexte 2D, jamais negative ni NaN. */
  function mesurer(ctx, contenu) {
    var mesure = ctx.measureText(contenu);
    var largeur = mesure && typeof mesure.width === 'number' && isFinite(mesure.width)
      ? mesure.width : 0;
    return largeur > 0 ? largeur : 0;
  }

  /* Coupe un texte trop large en gardant trois points. */
  function couper(ctx, contenu, largeurMax) {
    var points = Array.from(contenu);
    while (points.length > 0) {
      points.pop();
      var essai = points.join('') + '...';
      if (mesurer(ctx, essai) <= largeurMax) return essai;
    }
    return '...';
  }

  return {
    texte: texte,
    nombre: nombre,
    borner: borner,
    couleur: couleur,
    estObjet: estObjet,
    booleen: booleen,
    mesurer: mesurer,
    couper: couper
  };
});
