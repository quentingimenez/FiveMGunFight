/* Bouton RETOUR AU MENU du groupe PARTIE : visible seulement en partie.
   Bouton CASIER : masqué en partie (accessoires et aperçu réservés au lobby ;
   client.lua refuse aussi le casier et l'aperçu en partie).
   Écoute l'état envoyé au menu (state.me.mode) avant app.js, qui reconstruit
   ensuite la navigation clavier en ignorant les boutons masqués. Le clic
   ouvre dans app.js une confirmation OUI / NON (callback backToLobby). */
(function () {
  'use strict';

  window.addEventListener('message', function (event) {
    var message = event && event.data;
    if (!message || message.type !== 'state') return;
    var me = message.data && message.data.me;
    var mode = me && typeof me.mode === 'string' ? me.mode : '';
    var inMatch = mode !== '' && mode !== 'lobby';
    var button = document.getElementById('rail-item-lobby');
    if (button) button.classList.toggle('hidden', !inMatch);
    var locker = document.querySelector('.rail-item[data-key="loadout"]');
    if (!locker) return;
    locker.classList.toggle('hidden', inMatch);
    // Casier déjà affiché quand la partie commence : on passe aux règles.
    if (inMatch && locker.classList.contains('is-current')) {
      var rules = document.querySelector('.rail-item[data-key="rules"]');
      if (rules) rules.click();
    }
  });
})();
