/* Petit message de file du lobby (`gf_lobby:queue`) : file, votes, joueurs par
   mode et nombre en ligne. Il complète l'état déjà reçu, sans le remplacer.
   Module pur UMD, testé sous Node (tests/js/lobby_file.test.js) et exposé au
   navigateur (window.GFFile). Même règle que GFLobbyFile (file_client.lua). */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module === 'object' && module && module.exports) {
    module.exports = api;
  } else {
    root.GFFile = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  /* Complète `state` avec le message. Faux si l'un des deux est inutilisable. */
  function appliquer(state, message) {
    if (!state || !message || typeof message !== 'object') return false;
    if (typeof message.online === 'number') state.online = message.online;
    var modes = message.modes;
    if (modes && typeof modes === 'object' && Array.isArray(state.modes)) {
      for (var i = 0; i < state.modes.length; i += 1) {
        var joueurs = modes[state.modes[i].id];
        /* Nombre : mode disponible. false : mode arrêté. Absent : inchangé. */
        if (joueurs === undefined) continue;
        state.modes[i].players = joueurs || 0;
        state.modes[i].available = joueurs !== false;
      }
    }
    if (message.queue !== undefined) state.queue = message.queue || null;
    return true;
  }

  return { appliquer: appliquer };
});
