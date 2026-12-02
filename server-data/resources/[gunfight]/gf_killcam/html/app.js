'use strict';
/* gf_killcam : page NUI.
   Recoit les messages du Lua (init, start, stop, clip, play, close), pilote la
   capture et lit la killcam en plein ecran. Aucun message n est envoye si la
   page ne peut rien faire : elle poste une erreur et reste en vie. */
(function (global) {
  'use strict';

  var RESSOURCE = 'gf_killcam';
  try {
    if (typeof global.GetParentResourceName === 'function') {
      var nomRessource = global.GetParentResourceName();
      if (typeof nomRessource === 'string' && nomRessource.length > 0) RESSOURCE = nomRessource;
    }
  } catch (e) { /* NUI indisponible : on garde le nom par defaut. */ }

  var doc = typeof global.document !== 'undefined' ? global.document : null;
  var MARGE_GARDE_MS = 5000;

  function post(endpoint, charge) {
    try {
      return fetch('https://' + RESSOURCE + '/' + endpoint, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(charge || {})
      }).catch(function () { return null; });
    } catch (e) {
      return Promise.resolve(null);
    }
  }

  function raisonDe(erreur) {
    if (!erreur) return 'erreur inconnue';
    if (typeof erreur === 'string') return erreur;
    if (erreur.message) return String(erreur.message);
    return String(erreur);
  }

  function base64VersOctets(texte) {
    var binaire = global.atob(texte);
    var octets = new Uint8Array(binaire.length);
    for (var i = 0; i < binaire.length; i += 1) octets[i] = binaire.charCodeAt(i);
    return octets;
  }

  /* --- Capture ----------------------------------------------------------- */

  var capture = null;
  var configVideo = {};

  function assurerCapture() {
    if (capture) return capture;
    var api = global.GFKillcamCapture;
    if (!api || typeof api.createCapture !== 'function') return null;
    try {
      capture = api.createCapture({
        config: configVideo,
        onError: function (raison) {
          post('captureError', { reason: String(raison) });
        }
      });
    } catch (e) {
      capture = null;
      post('captureError', { reason: 'capture impossible : ' + raisonDe(e) });
    }
    return capture;
  }

  /* --- Lecture plein ecran ----------------------------------------------- */

  var couche = doc ? doc.getElementById('replay') : null;
  var lecteur = doc ? doc.getElementById('player') : null;
  var nomTueur = doc ? doc.getElementById('killer-name') : null;
  var boutonPasser = doc ? doc.getElementById('skip') : null;

  var segments = [];
  var indexSegment = 0;
  var urls = [];
  var minuteurGarde = null;
  var fini = true;

  function montrer(visible) {
    if (!couche) return;
    couche.classList.toggle('hidden', !visible);
    couche.setAttribute('aria-hidden', visible ? 'false' : 'true');
  }

  function revoquerUrls() {
    for (var i = 0; i < urls.length; i += 1) {
      try { global.URL.revokeObjectURL(urls[i]); } catch (e) { /* URL deja liberee */ }
    }
    urls = [];
  }

  /* Termine la lecture une seule fois : killcamEnded, killcamSkip, ou rien. */
  function terminerLecture(evenement) {
    if (fini) return;
    fini = true;
    if (minuteurGarde) {
      global.clearTimeout(minuteurGarde);
      minuteurGarde = null;
    }
    segments = [];
    indexSegment = 0;
    if (lecteur) {
      try { lecteur.pause(); } catch (e) { /* deja arrete */ }
      try {
        lecteur.removeAttribute('src');
        lecteur.load();
      } catch (e) { /* element indisponible */ }
    }
    revoquerUrls();
    montrer(false);
    if (evenement) post(evenement, {});
  }

  function echecLecture(raison) {
    if (fini) return;
    terminerLecture(null);
    post('killcamError', { reason: raison });
  }

  function lireSegment(index) {
    if (fini) return;
    if (!lecteur || index >= segments.length) {
      terminerLecture('killcamEnded');
      return;
    }
    indexSegment = index;
    var url;
    try {
      url = global.URL.createObjectURL(new Blob([segments[index]], { type: 'video/webm' }));
    } catch (e) {
      echecLecture('segment illisible : ' + raisonDe(e));
      return;
    }
    urls.push(url);
    lecteur.src = url;
    var lecture = null;
    try {
      lecture = lecteur.play();
    } catch (e) {
      echecLecture('lecture impossible : ' + raisonDe(e));
      return;
    }
    if (lecture && typeof lecture.catch === 'function') {
      lecture.catch(function (e) { echecLecture('lecture refusee : ' + raisonDe(e)); });
    }
  }

  function jouer(liste, dureeMs, nom) {
    if (!lecteur || !couche) return;
    if (minuteurGarde) {
      global.clearTimeout(minuteurGarde);
      minuteurGarde = null;
    }
    revoquerUrls();
    fini = false;
    segments = [];
    indexSegment = 0;

    var bruts = Array.isArray(liste) ? liste : [];
    for (var i = 0; i < bruts.length; i += 1) {
      if (typeof bruts[i] !== 'string' || bruts[i].length === 0) continue;
      try {
        segments.push(base64VersOctets(bruts[i]));
      } catch (e) { /* segment ignore */ }
    }
    if (nomTueur) nomTueur.textContent = typeof nom === 'string' ? nom : '';

    if (!segments.length) {
      fini = true;
      post('killcamError', { reason: 'aucun segment lisible' });
      return;
    }

    var garde = Math.round(Number(dureeMs));
    if (!isFinite(garde) || garde <= 0) garde = 8000;
    montrer(true);
    /* Garde-fou : si 'ended' ne vient jamais, la page rend la main. */
    minuteurGarde = global.setTimeout(function () {
      minuteurGarde = null;
      terminerLecture('killcamEnded');
    }, garde + MARGE_GARDE_MS);
    lireSegment(0);
  }

  if (lecteur) {
    lecteur.addEventListener('ended', function () {
      if (fini) return;
      if (indexSegment + 1 < segments.length) lireSegment(indexSegment + 1);
      else terminerLecture('killcamEnded');
    });
    lecteur.addEventListener('error', function () {
      if (fini) return;
      echecLecture('lecture video impossible');
    });
  }

  if (boutonPasser) {
    boutonPasser.addEventListener('click', function (evenement) {
      if (evenement && evenement.preventDefault) evenement.preventDefault();
      terminerLecture('killcamSkip');
    });
  }

  if (typeof global.addEventListener === 'function') {
    global.addEventListener('keydown', function (evenement) {
      if (fini || !couche || couche.classList.contains('hidden')) return;
      var touche = evenement && (evenement.key || evenement.code);
      if (touche === 'Escape' || touche === 'Esc') {
        if (evenement.preventDefault) evenement.preventDefault();
        terminerLecture('killcamSkip');
      }
    });

    /* --- Messages NUI ---------------------------------------------------- */

    global.addEventListener('message', function (evenement) {
      var data = evenement && evenement.data;
      if (!data || typeof data.action !== 'string') return;

      switch (data.action) {
        case 'init': {
          configVideo = data.config && typeof data.config === 'object' ? data.config : {};
          var actif = assurerCapture();
          if (actif && typeof actif.setConfig === 'function') actif.setConfig(configVideo);
          break;
        }
        case 'hud': {
          var pourHud = assurerCapture();
          if (pourHud && typeof pourHud.hud === 'function') pourHud.hud(data.message);
          break;
        }
        case 'hudEtat': {
          var pourHudEtat = assurerCapture();
          if (pourHudEtat && typeof pourHudEtat.hudEtat === 'function') {
            pourHudEtat.hudEtat(data.etat);
          }
          break;
        }
        case 'horloge': {
          var pourHorloge = assurerCapture();
          if (pourHorloge && typeof pourHorloge.horloge === 'function') {
            pourHorloge.horloge(data.epochMs);
          }
          break;
        }
        case 'identite': {
          var pourIdentite = assurerCapture();
          if (pourIdentite && typeof pourIdentite.identite === 'function') {
            pourIdentite.identite({ nom: data.nom, id: data.id });
          }
          break;
        }
        case 'start': {
          var pourStart = assurerCapture();
          if (!pourStart) {
            post('captureError', { reason: 'capture indisponible' });
            break;
          }
          Promise.resolve(pourStart.start()).then(function () {
            return null;
          }, function (e) {
            post('captureError', { reason: raisonDe(e) });
          });
          break;
        }
        case 'stop': {
          if (capture) {
            Promise.resolve(capture.stop()).catch(function () { return null; });
          }
          break;
        }
        case 'clip': {
          var ticket = data.ticket;
          var duree = Math.round(Number(data.durationMs));
          if (!isFinite(duree) || duree <= 0) duree = 8000;
          if (!capture) {
            post('killcamClip', { ticket: ticket, ok: false, reason: 'capture indisponible' });
            break;
          }
          Promise.resolve(capture.clip(duree)).then(function (resultat) {
            if (resultat && resultat.ok && resultat.segments && resultat.segments.length > 0) {
              post('killcamClip', { ticket: ticket, ok: true, segments: resultat.segments });
            } else {
              post('killcamClip', {
                ticket: ticket,
                ok: false,
                reason: (resultat && resultat.reason) || 'clip indisponible'
              });
            }
          }, function (e) {
            post('killcamClip', { ticket: ticket, ok: false, reason: raisonDe(e) });
          });
          break;
        }
        case 'play': {
          jouer(data.segments, data.durationMs, data.killerName);
          break;
        }
        case 'close': {
          terminerLecture(null);
          break;
        }
        default:
          break;
      }
    });
  }

  var api = {
    post: post,
    jouer: jouer,
    terminerLecture: terminerLecture
  };

  if (typeof module !== "undefined" && module.exports) module.exports = api;
  else global.GFKillcamApp = api;

  if (doc) post('killcamReady', {});
})(typeof globalThis !== "undefined" ? globalThis : this);
