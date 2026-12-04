/* Navigation du rail : module pur, testable sous Node et exposé au navigateur.
   nextIndex(count, current, delta) -> index dans [0, count - 1], ou -1 si la
   navigation est impossible. current invalide : +1 -> 0, sinon -> count - 1. */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module === 'object' && module && module.exports) {
    module.exports = api;
  } else {
    root.GFMenuNav = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  function nextIndex(count, current, delta) {
    if (!Number.isInteger(count) || count < 1) return -1;
    var start = Number.isInteger(current) && current >= 0 && current < count ? current : -1;
    if (!Number.isInteger(delta)) return start;
    if (start === -1) return delta > 0 ? 0 : count - 1;
    return ((start + delta) % count + count) % count;
  }

  /* indexParCle(cles, cle) -> position de l'item du rail qui porte cette clé
     (data-key), ou -1. Sert à ouvrir le menu directement sur un onglet. */
  function indexParCle(cles, cle) {
    if (!Array.isArray(cles) || typeof cle !== 'string' || cle === '') return -1;
    return cles.indexOf(cle);
  }

  /* ouvrir(items, cle, focus, activer) : focus sur le premier item du rail à
     l'ouverture du menu ; si `cle` désigne un item (ouverture directe depuis
     Paramètres du lobby -> CROSSHAIR), il est activé comme par un clic. Clé
     inconnue ou item masqué : le menu reste sur son accueil. Rend la position
     visée, ou -1. */
  function ouvrir(items, cle, focus, activer) {
    var liste = Array.isArray(items) ? items : [];
    focus(0, true);
    var vise = indexParCle(liste.map(function (node) { return node.getAttribute('data-key'); }), cle);
    if (vise < 0) return -1;
    focus(vise, true);
    activer(liste[vise]);
    return vise;
  }

  return { nextIndex: nextIndex, indexParCle: indexParCle, ouvrir: ouvrir };
});
