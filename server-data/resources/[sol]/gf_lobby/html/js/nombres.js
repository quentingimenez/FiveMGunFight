/* Compteurs de l'éditeur de personnage (creator.js) : − et + bouclent aux
   bornes (de 0 on passe directement à la dernière valeur, et inversement), et
   la valeur se saisit au clavier. Module pur UMD, testé sous Node
   (tests/js/lobby_nombres.test.js) et exposé au navigateur (window.GFNombres). */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module === 'object' && module && module.exports) {
    module.exports = api;
  } else {
    root.GFNombres = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  /* Valeur suivante (delta +1) ou précédente (-1), en bouclant dans [min, max]. */
  function boucler(valeur, delta, min, max) {
    if (max <= min) return min;
    var suivante = valeur + delta;
    if (suivante > max) return min;
    if (suivante < min) return max;
    return suivante;
  }

  /* Texte saisi -> entier dans [min, max], ou null s'il n'est pas un nombre. */
  function lireSaisie(texte, min, max) {
    if (typeof texte !== 'string' || texte.trim() === '') return null;
    var nombre = Number(texte.trim());
    if (!Number.isFinite(nombre)) return null;
    nombre = Math.trunc(nombre);
    return Math.min(max, Math.max(min, nombre));
  }

  return { boucler: boucler, lireSaisie: lireSaisie };
});
