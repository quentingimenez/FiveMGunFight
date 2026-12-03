/* Navigation des onglets du panneau : seuls les onglets visibles (sans classe « hidden »)
   entrent dans l'ordre, dans l'ordre du document. Pur : aucun DOM ici, les éléments
   reçoivent juste getAttribute('data-tab') et classList.contains('hidden').
   Testé par tests/js/admin_onglets.test.js. */
(function (racine, fabrique) {
  'use strict';
  var api = fabrique();
  if (typeof module === 'object' && module && module.exports) {
    module.exports = api;
  } else {
    racine.AdminOnglets = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  /** Noms des onglets visibles, dans l'ordre du document. */
  function visibles(boutons) {
    return Array.prototype.filter.call(boutons, function (b) {
      return !b.classList.contains('hidden');
    }).map(function (b) { return b.getAttribute('data-tab'); });
  }

  /** Onglet à afficher quand l'actif n'est plus visible : « players » si possible, sinon le premier. */
  function apresChangementDroits(ordre, actif) {
    if (ordre.indexOf(actif) >= 0) { return actif; }
    if (ordre.indexOf('players') >= 0) { return 'players'; }
    return ordre.length > 0 ? ordre[0] : 'players';
  }

  /** Onglet suivant (sens 1) ou précédent (sens -1), circulaire, parmi les visibles. */
  function suivant(ordre, actif, sens) {
    var index = ordre.indexOf(actif);
    if (index < 0 || ordre.length === 0) { return apresChangementDroits(ordre, actif); }
    return ordre[(index + sens + ordre.length) % ordre.length];
  }

  return { visibles: visibles, suivant: suivant, apresChangementDroits: apresChangementDroits };
});
