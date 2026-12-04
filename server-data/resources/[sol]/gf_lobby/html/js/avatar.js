/* Avatar des joueurs (profil, escouade, invitations) : photo Cfx.re, Steam ou
   Discord quand le serveur la fournit (gf_lobby/cfx.lua), sinon l'initiale sur
   fond coloré comme avant. Seules les photos de ces trois sites passent ; une
   photo qui ne charge pas rend l'initiale. Module UMD testé sous Node
   (tests/js/lobby_avatar.test.js) et exposé au navigateur (window.GFAvatar). */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module === 'object' && module && module.exports) {
    module.exports = api;
  } else {
    root.GFAvatar = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  var MOTIFS = [
    /^https:\/\/forum\.cfx\.re\/(user_avatar|letter_avatar_proxy)\/[\w.\-/]+$/,
    /^https:\/\/avatars\.[\w.]*steamstatic\.com\/[\w/]+\.jpg$/,
    /^https:\/\/cdn\.discordapp\.com\/avatars\/\d+\/\w+\.png\?size=128$/,
  ];

  function urlSure(url) {
    if (typeof url !== 'string' || url.length > 260 || url.indexOf('..') >= 0) return null;
    return MOTIFS.some(function (motif) { return motif.test(url); }) ? url : null;
  }

  /* Bloc d'avatar : classe CSS, texte de repli (initiale), teinte et photo. */
  function creer(classe, texte, teinte, url) {
    var bloc = document.createElement('div');
    bloc.className = classe;
    bloc.textContent = texte;
    bloc.setAttribute('aria-hidden', 'true');
    bloc.style.setProperty('--avatar-hue', String(teinte));
    var photo = urlSure(url);
    if (photo) {
      var image = document.createElement('img');
      image.className = 'avatar-photo';
      image.alt = '';
      image.referrerPolicy = 'no-referrer';
      image.addEventListener('error', function () {
        image.remove();
        bloc.classList.remove('has-photo');
      });
      image.src = photo;
      bloc.classList.add('has-photo');
      bloc.appendChild(image);
    }
    return bloc;
  }

  return { urlSure: urlSure, creer: creer };
});
