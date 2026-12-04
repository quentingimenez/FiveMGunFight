/* Musique du lobby et barre de volume (à droite du logo, en haut à gauche).
   Le morceau est html/audio/lobby.mp3 : il n'est pas versionné (.gitignore) ;
   sans fichier, la barre de volume reste cachée. Il joue tant que le lobby est
   affiché et s'arrête au lancement d'une partie. Volume gardé dans le stockage
   local de la page NUI. ES5 strict, après app.js ; les fonctions pures sont
   testées par tests/js/lobby_musique.test.js. Le panneau Paramètres règle la
   même musique par window.LobbyMusique (etat, regler, reglerCran, basculer,
   abonner) ; etat().cran est la position du curseur, 0 à 100. */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  else api.demarrer(root);
})(this, function () {
  'use strict';

  var DEFAUT = 0.2;
  var EXPOSANT = 2.2; // loi de puissance du curseur de volume
  var CLE = 'gf_lobby_volume';
  var SOURCE = 'audio/lobby.mp3';
  var HAUT_PARLEUR = 'M3 9h4l5-4v14l-5-4H3z';
  var ONDES = 'M15.5 8.5a5 5 0 010 7M18 6a8.5 8.5 0 010 12';
  var MUET = 'M16 9l5 6M21 9l-5 6';

  // Volume stocké (texte) -> nombre entre 0 et 1, sinon le défaut.
  function volumeLu(texte) {
    if (typeof texte !== 'string' || texte === '') return DEFAUT;
    var v = Number(texte);
    return isFinite(v) && v >= 0 && v <= 1 ? v : DEFAUT;
  }

  // Curseur 0 à 100 (texte) -> volume 0 à 1, borné. L'oreille n'entend pas le
  // volume de façon linéaire : la loi de puissance rend la course régulière à
  // l'écoute. Même courbe que gf_loadscreen/html/js/chargement.js
  // (tests/js/volume_progressif.test.js).
  function volumeCurseur(texte) {
    var v = Number(texte);
    if (!isFinite(v)) return 0;
    return Math.pow(Math.min(100, Math.max(0, v)) / 100, EXPOSANT);
  }

  // Inverse de volumeCurseur : volume 0 à 1 -> cran du curseur.
  function curseurVolume(volume) {
    return Math.round(Math.pow(volume, 1 / EXPOSANT) * 100);
  }

  // Valeur donnée à regler() -> volume 0 à 1, borné ; null si ce n'est pas un nombre.
  function volumeSaisi(valeur) {
    if (typeof valeur === 'string' && valeur.trim() !== '') valeur = Number(valeur);
    if (typeof valeur !== 'number' || !isFinite(valeur)) return null;
    return Math.min(1, Math.max(0, valeur));
  }

  function demarrer(win) {
    var Lobby = win.Lobby;
    var doc = win.document;
    if (!Lobby || typeof Lobby.on !== 'function') return;

    var volume = DEFAUT;
    try { volume = volumeLu(win.localStorage.getItem(CLE)); } catch (e) { volume = DEFAUT; }
    var muet = false;
    var disponible = false; // morceau chargé (canplay) ; faux s'il manque (error)
    var voulu = false; // le lobby est affiché : la musique doit jouer
    var abonnes = []; // fonctions prévenues à chaque changement (abonner)
    var audio = new win.Audio(SOURCE);
    audio.loop = true;
    audio.preload = 'auto';

    var boite = null;
    var bouton = null;
    var curseur = null;
    var icone = null;

    function svg(trace) {
      var ns = 'http://www.w3.org/2000/svg';
      var s = doc.createElementNS(ns, 'svg');
      s.setAttribute('viewBox', '0 0 24 24');
      s.setAttribute('aria-hidden', 'true');
      trace.forEach(function (d, i) {
        var p = doc.createElementNS(ns, 'path');
        p.setAttribute('d', d);
        if (i > 0) p.setAttribute('class', 'trait');
        s.appendChild(p);
      });
      return s;
    }

    function rendre() {
      if (!boite) return;
      var silence = muet || volume === 0;
      if (icone) bouton.removeChild(icone);
      icone = svg(silence ? [HAUT_PARLEUR, MUET] : [HAUT_PARLEUR, ONDES]);
      bouton.appendChild(icone);
      bouton.setAttribute('aria-label', silence ? 'Activer la musique' : 'Couper la musique');
      var position = curseurVolume(volume);
      curseur.value = String(position);
      curseur.style.setProperty('--niveau', (muet ? 0 : position) + '%');
      boite.classList.toggle('is-muet', silence);
    }

    function appliquer() {
      audio.volume = muet ? 0 : volume;
      if (voulu && !muet && volume > 0) {
        var essai = audio.play();
        if (essai && typeof essai.catch === 'function') essai.catch(function () { /* lecture refusée : nouvel essai au prochain clic */ });
      } else {
        audio.pause();
      }
      rendre();
    }

    // Stocke le volume ; le muet ne l'est jamais (il ne survit pas à un rechargement).
    function stocker() {
      try { win.localStorage.setItem(CLE, String(volume)); } catch (e) { /* stockage indisponible */ }
    }

    function etat() {
      return { volume: volume, cran: curseurVolume(volume), muet: muet, disponible: disponible };
    }

    // Prévient chaque abonné ; la liste est copiée, un abonné peut se désabonner pendant l'appel.
    function annoncer() {
      var courant = etat();
      abonnes.slice().forEach(function (fn) { fn(courant); });
    }

    // Morceau chargé ou absent : le panneau n'est prévenu que si la valeur change.
    function fixerDisponible(valeur) {
      if (disponible === valeur) return;
      disponible = valeur;
      annoncer();
    }

    // Règle le volume (borné à 0-1) et remet le son s'il était coupé. Une valeur non numérique est ignorée.
    function regler(valeur) {
      var nouveau = volumeSaisi(valeur);
      if (nouveau === null) return;
      volume = nouveau;
      muet = false;
      stocker();
      appliquer();
      annoncer();
    }

    // Même réglage en crans du curseur (0 à 100), sur la courbe de la barre du logo.
    function reglerCran(cran) {
      var position = typeof cran === 'string' && cran.trim() !== '' ? Number(cran) : cran;
      if (typeof position !== 'number' || !isFinite(position)) return;
      regler(volumeCurseur(position));
    }

    // Coupe ou remet le son, sans toucher au volume réglé. Un volume nul est relevé au défaut en remettant le son.
    function basculer() {
      muet = !muet;
      if (!muet && volume === 0) { volume = DEFAUT; stocker(); }
      appliquer();
      annoncer();
    }

    // fn(etat) à chaque changement, sans appel immédiat ; renvoie la fonction qui désabonne.
    function abonner(fn) {
      if (typeof fn !== 'function') return function () {};
      abonnes.push(fn);
      return function () {
        var i = abonnes.indexOf(fn);
        if (i >= 0) abonnes.splice(i, 1);
      };
    }

    function monter() {
      var marque = doc.querySelector('#brand');
      if (!marque || boite) return;
      boite = doc.createElement('div');
      boite.className = 'lobby-volume hidden';
      bouton = doc.createElement('button');
      bouton.type = 'button';
      bouton.className = 'lobby-volume-btn';
      bouton.addEventListener('click', function () { basculer(); });
      curseur = doc.createElement('input');
      curseur.type = 'range';
      curseur.min = '0';
      curseur.max = '100';
      curseur.step = '1';
      curseur.className = 'lobby-volume-range';
      curseur.setAttribute('aria-label', 'Volume de la musique du lobby');
      curseur.addEventListener('input', function () { regler(volumeCurseur(curseur.value)); });
      boite.appendChild(bouton);
      boite.appendChild(curseur);
      marque.appendChild(boite);
      rendre();
    }

    // Fichier présent : la barre apparaît ; absent : elle reste cachée.
    audio.addEventListener('canplay', function () { fixerDisponible(true); if (boite) boite.classList.remove('hidden'); });
    audio.addEventListener('error', function () { fixerDisponible(false); if (boite) boite.classList.add('hidden'); });

    // Réglages du panneau Paramètres : la même musique que la barre du logo.
    win.LobbyMusique = { etat: etat, regler: regler, reglerCran: reglerCran, basculer: basculer, abonner: abonner };

    Lobby.on('state', function (state) {
      monter();
      voulu = !!(state && state.me && state.me.inLobby);
      appliquer();
    });
    Lobby.on('launching', function () { voulu = false; appliquer(); });
    Lobby.on('close', function () { voulu = false; appliquer(); });
    // Lecture automatique refusée par le navigateur : on relance au premier clic.
    doc.addEventListener('mousedown', function () { if (voulu && audio.paused) appliquer(); });

    if (doc.readyState === 'loading') doc.addEventListener('DOMContentLoaded', monter);
    else monter();
  }

  return {
    volumeLu: volumeLu, volumeCurseur: volumeCurseur, curseurVolume: curseurVolume,
    DEFAUT: DEFAUT, demarrer: demarrer
  };
});
