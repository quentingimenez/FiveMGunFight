/* Bouton RETOUR AU MENU du groupe PARTIE : visible seulement en partie.
   Écoute l'état envoyé au menu (state.me.mode) avant app.js, qui reconstruit
   ensuite la navigation clavier en ignorant les boutons masqués. Le clic
   ouvre dans app.js une confirmation OUI / NON (callback backToLobby). */
(function () {
  'use strict';

  window.addEventListener('message', function (event) {
    var message = event && event.data;
    if (!message || message.type !== 'state') return;
    var button = document.getElementById('rail-item-lobby');
    if (!button) return;
    var me = message.data && message.data.me;
    var mode = me && typeof me.mode === 'string' ? me.mode : '';
    button.classList.toggle('hidden', mode === '' || mode === 'lobby');
  });
})();
