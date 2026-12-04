'use strict';
// Logique pure de l'écran de chargement (sans DOM) : progression, libellés,
// volume. Testée par tests/js/loadscreen_chargement.test.js.
(function (racine) {
  const VOLUME_DEFAUT = 0.3;
  // Loi de puissance du curseur de volume.
  const EXPOSANT = 2.2;
  // Part de la barre donnée aux étapes d'initialisation (le reste suit loadFraction).
  const PART_INIT = 0.25;

  function etatInitial() {
    return { fraction: 0, init: 0, initTotal: 0, initFait: 0 };
  }

  function nombre(v) {
    return typeof v === 'number' && Number.isFinite(v) ? v : null;
  }

  function recevoir(etat, msg) {
    if (!msg || typeof msg !== 'object') return etat;
    switch (msg.eventName) {
      case 'loadProgress': {
        const f = nombre(msg.loadFraction);
        if (f === null) return etat;
        return Object.assign({}, etat, { fraction: Math.max(etat.fraction, Math.min(Math.max(f, 0), 1)) });
      }
      case 'startInitFunctionOrder': {
        const n = nombre(msg.count);
        if (n === null || n <= 0) return etat;
        return Object.assign({}, etat, { initTotal: etat.initTotal + n });
      }
      case 'initFunctionInvoking': {
        if (!etat.initTotal) return etat;
        const fait = Math.min(etat.initFait + 1, etat.initTotal);
        const init = Math.max(etat.init, fait / etat.initTotal);
        return Object.assign({}, etat, { initFait: fait, init });
      }
      default:
        return etat;
    }
  }

  function termine(etat) {
    return etat.fraction >= 1;
  }

  // Pourcentage visé : 100 seulement quand le jeu est entièrement chargé.
  function cible(etat) {
    if (termine(etat)) return 100;
    const p = (PART_INIT * etat.init + (1 - PART_INIT) * etat.fraction) * 100;
    return Math.min(Math.max(p, etat.fraction * 100), 99);
  }

  function libelle(etat) {
    if (termine(etat)) return 'Connexion au serveur';
    if (etat.fraction > 0.6) return 'Chargement de la ville';
    if (etat.fraction > 0.05 || etat.init > 0) return 'Chargement des ressources';
    return 'Préparation';
  }

  // Avance l'affichage vers la cible (rattrapage exponentiel), sans recul.
  function lisser(affiche, viser, dt) {
    if (affiche >= viser) return affiche;
    const k = 1 - Math.exp(-dt * 3.2);
    const v = affiche + (viser - affiche) * k;
    return viser - v < 0.005 ? viser : v;
  }

  function volumeBorne(v) {
    const n = typeof v === 'string' ? parseFloat(v) : v;
    if (typeof n !== 'number' || !Number.isFinite(n)) return VOLUME_DEFAUT;
    return Math.min(Math.max(n, 0), 1);
  }

  // Curseur 0 à 100 -> volume 0 à 1. L'oreille n'entend pas le volume de façon
  // linéaire : la loi de puissance rend la course régulière à l'écoute. Même
  // courbe que gf_lobby/html/js/musique.js (tests/js/volume_progressif.test.js).
  function volumeCurseur(position) {
    const v = Number(position);
    if (!Number.isFinite(v)) return 0;
    return Math.pow(Math.min(Math.max(v, 0), 100) / 100, EXPOSANT);
  }

  // Inverse de volumeCurseur : volume 0 à 1 -> cran du curseur.
  function curseurVolume(volume) {
    return Math.round(Math.pow(volume, 1 / EXPOSANT) * 100);
  }

  function estToucheMuet(ev) {
    if (!ev || ev.repeat) return false;
    return ev.code === 'Space' || ev.key === ' ';
  }

  const api = { VOLUME_DEFAUT, etatInitial, recevoir, termine, cible, libelle, lisser,
    volumeBorne, volumeCurseur, curseurVolume, estToucheMuet };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else racine.Chargement = api;
})(typeof window !== 'undefined' ? window : this);
