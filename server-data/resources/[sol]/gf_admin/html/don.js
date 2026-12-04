/* Résultat du bouton DONNER ARME : le serveur répond par gf_admin:giveResult
   (arme ajoutée avec tous ses coloris, déjà possédée, joueur absent...),
   affiché sous le bouton pendant quelques secondes. Le texte vient du serveur
   et passe par textContent. */
(function () {
  'use strict';

  var DUREE_MS = 6000;
  var minuterie = null;

  window.addEventListener('message', function (event) {
    var message = event && event.data;
    if (!message || message.type !== 'giveResult') return;
    var zone = document.getElementById('give-status');
    if (!zone) return;
    zone.textContent = typeof message.message === 'string' ? message.message : '';
    zone.classList.remove('hidden');
    zone.classList.toggle('is-ok', message.ok === true);
    zone.classList.toggle('is-error', message.ok !== true);
    window.clearTimeout(minuterie);
    minuterie = window.setTimeout(function () { zone.classList.add('hidden'); }, DUREE_MS);
  });
})();
