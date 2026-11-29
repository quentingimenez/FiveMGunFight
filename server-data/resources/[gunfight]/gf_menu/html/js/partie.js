/* Bouton RETOUR AU MENU (groupe SERVEUR, en rouge au-dessus de QUITTER) :
   visible seulement en partie.
   Bouton CASIER : masqué en partie (accessoires et aperçu réservés au lobby ;
   client.lua refuse aussi le casier et l'aperçu en partie).
   Le mode arrive avec l'ouverture (message `open`, lu sur le state bag local)
   pour que le bouton s'affiche en même temps que les autres, puis avec chaque
   état du serveur (state.me.mode). Ce script s'exécute avant app.js, qui
   reconstruit ensuite la navigation clavier en ignorant les boutons masqués.
   Le clic ouvre dans app.js une confirmation OUI / NON (callback backToLobby). */
(function () {
  'use strict';

  function appliquer(mode) {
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
  }

  window.addEventListener('message', function (event) {
    var message = event && event.data;
    if (!message) return;
    var data = message.data;
    if (message.type === 'open') {
      if (data && typeof data.mode === 'string') appliquer(data.mode);
      return;
    }
    if (message.type !== 'state') return;
    var me = data && data.me;
    appliquer(me && typeof me.mode === 'string' ? me.mode : '');
  });
})();
