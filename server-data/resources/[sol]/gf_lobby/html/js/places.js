/* Places d'un mode sur les cartes du lobby (modes.js) : « 12 joueurs », ou
   « 100/100 joueurs » quand le mode a un plafond. Module pur UMD, testé sous
   Node (tests/js/lobby_places.test.js) et exposé au navigateur
   (window.GFPlaces). Affichage seulement : le serveur décide des entrées. */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module === 'object' && module && module.exports) {
    module.exports = api;
  } else {
    root.GFPlaces = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  function nombre(valeur) {
    return Number(valeur) || 0;
  }

  function libelle(mode) {
    var n = nombre(mode && mode.players);
    var max = nombre(mode && mode.maxPlayers);
    if (max > 0) return n + '/' + max + ' joueurs';
    return n + (n === 1 ? ' joueur' : ' joueurs');
  }

  function pleine(mode) {
    var max = nombre(mode && mode.maxPlayers);
    return max > 0 && nombre(mode.players) >= max;
  }

  return { libelle: libelle, pleine: pleine };
});
