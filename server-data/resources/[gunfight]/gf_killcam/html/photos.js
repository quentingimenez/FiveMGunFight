/* Photos d armes du HUD, pour la video. Chaque photo passe par fetch puis
   createImageBitmap, jamais par une balise img : une image d une autre origine
   rendrait le canvas illisible (« tainted ») et couperait la capture. Un echec
   laisse simplement la silhouette. Module sans DOM. */
(function (racine, fabrique) {
  'use strict';
  var api = fabrique();
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    racine.GFKillcamPhotos = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  var PHOTOS_MAX = 32;
  var URL_MAX = 400000;
  var NOM = /^\w{1,64}$/;
  var PREFIXES = ['https://cfx-nui-gf_thumbs/', 'data:image/png;base64,',
    'data:image/jpeg;base64,', 'data:image/webp;base64,'];

  function urlSure(url) {
    return typeof url === 'string' && url.length <= URL_MAX &&
      PREFIXES.some(function (p) { return url.slice(0, p.length) === p; });
  }

  function fermer(image) {
    try { if (image && typeof image.close === 'function') image.close(); } catch (e) { /* deja fermee */ }
  }

  /* options : { fetch, createImageBitmap, onChange } */
  function creer(options) {
    var charges = new Map();      /* nom -> { url, image } , ordre d arrivee */

    function demander(nom, entree) {
      /* (0, f)() : appel sans objet, sinon FiveM leve « Illegal invocation ». */
      Promise.resolve().then(function () {
        return (0, options.fetch)(entree.url);
      }).then(function (reponse) {
        if (!reponse || !reponse.ok) throw new Error('photo indisponible');
        return reponse.blob();
      }).then(function (blob) {
        return (0, options.createImageBitmap)(blob);
      }).then(function (image) {
        if (charges.get(nom) !== entree) { fermer(image); return; }
        entree.image = image;
        if (typeof options.onChange === 'function') options.onChange();
      }).catch(function () { /* la silhouette reste */ });
    }

    function charger(table) {
      if (typeof options.fetch !== 'function' || typeof options.createImageBitmap !== 'function') return;
      if (table === null || typeof table !== 'object') return;
      Object.keys(table).forEach(function (nom) {
        var url = table[nom];
        if (!NOM.test(nom) || !urlSure(url)) return;
        var ancienne = charges.get(nom);
        if (ancienne && ancienne.url === url) return;
        if (ancienne) { fermer(ancienne.image); charges.delete(nom); }
        var entree = { url: url, image: null };
        charges.set(nom, entree);
        if (charges.size > PHOTOS_MAX) {
          var vieux = charges.keys().next().value;
          fermer(charges.get(vieux).image);
          charges.delete(vieux);
        }
        demander(nom, entree);
      });
    }

    function obtenir(nom) {
      var entree = charges.get(nom);
      return entree ? entree.image : null;
    }

    return { charger: charger, obtenir: obtenir };
  }

  return { creer: creer };
});
