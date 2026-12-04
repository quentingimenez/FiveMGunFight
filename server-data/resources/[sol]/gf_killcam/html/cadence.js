/* Cadence d'images sans derive : echeances fixes t0 + n * (1000 / fps).
   Module pur, utilisable dans le navigateur (window.GFKillcamCadence) et sous Node. */
(function (racine, fabrique) {
  'use strict';
  var api = fabrique();
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    racine.GFKillcamCadence = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  var EPSILON = 1e-9;

  /* Creer un compteur de cadence. fps > 0, t0 en millisecondes. */
  function creer(fps, t0Ms) {
    var frequence = Number(fps);
    if (!isFinite(frequence) || frequence <= 0) {
      throw new Error('GFKillcamCadence.creer : fps invalide');
    }
    var periode = 1000 / frequence;
    var t0 = (typeof t0Ms === 'number' && isFinite(t0Ms)) ? t0Ms : 0;

    /* Index entier de la prochaine echeance non encore consommee.
       On ne stocke jamais une date flottante accumulee. */
    var prochainIndex = 0;

    var compteur = {
      perdues: 0,

      /* Renvoie true si au moins une echeance est atteinte a tMs.
         Au plus une prise par appel ; les echeances intermediaires
         sautees sont comptabilisees dans .perdues. */
      prendre: function (tMs) {
        var temps = Number(tMs);
        if (!isFinite(temps)) return false;

        /* Index de la derniere echeance due a cet instant. L'epsilon
           absorbe l'erreur d'arrondi sur les bornes exactes. */
        var indexDu = Math.floor((temps - t0) / periode + EPSILON);
        if (indexDu < prochainIndex) return false;

        var sautees = indexDu - prochainIndex;
        prochainIndex = indexDu + 1;
        if (sautees > 0) compteur.perdues += sautees;
        return true;
      }
    };

    return compteur;
  }

  return { creer: creer };
});
