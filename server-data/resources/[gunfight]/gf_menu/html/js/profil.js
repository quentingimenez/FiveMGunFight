/* Photo de profil Cfx.re de la carte de profil (#avatar). app.js y écrit
   l'initiale à chaque état ; ce script, chargé après lui, pose la photo par
   dessus quand l'état en fournit une (state.me.avatar, vérifiée par
   menu_state.lua). Une photo qui ne charge pas rend l'initiale. */
(function () {
  'use strict';

  var MOTIF = /^https:\/\/forum\.cfx\.re\/(user_avatar|letter_avatar_proxy)\/[\w.\-/]+$/;

  window.addEventListener('message', function (event) {
    var message = event && event.data;
    if (!message || message.type !== 'state') return;
    var me = message.data && message.data.me;
    var url = me && typeof me.avatar === 'string' && me.avatar.indexOf('..') < 0 ? me.avatar : '';
    var bloc = document.getElementById('avatar');
    if (!bloc) return;
    var ancienne = bloc.querySelector('img');
    if (ancienne) ancienne.remove();
    bloc.classList.remove('has-photo');
    if (!MOTIF.test(url)) return;
    var image = document.createElement('img');
    image.className = 'avatar-photo';
    image.alt = '';
    image.referrerPolicy = 'no-referrer';
    image.addEventListener('error', function () {
      image.remove();
      bloc.classList.remove('has-photo');
    });
    image.src = url;
    bloc.classList.add('has-photo');
    bloc.appendChild(image);
  });
})();
