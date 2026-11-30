'use strict';
/* gf_killcam : capture de l image du jeu en video.
   Chaine reprise de gf_screen, validee en jeu :
   THREE.CfxTexture -> ShaderMaterial -> WebGLRenderTarget -> readRenderTargetPixels
   -> ImageData -> canvas 2D.
   Deux encodeurs derriere la meme interface :
   - principal, WebCodecs : VideoEncoder vp8, anneau de chunks encodes horodates ;
   - repli, MediaRecorder : captureStream du canvas 2D et videoBitsPerSecond, anneau
     de segments autonomes redemarres toutes les segmentMs.
   Aucun acces au DOM au chargement : tout est cree par createCapture(). */
(function (global) {
  'use strict';

  var support = global.GFKillcamSupport;
  if (!support) {
    throw new Error('GFKillcamSupport absent : charger html/support.js avant html/capture.js');
  }

  var normaliserConfig = support.normaliserConfig;
  var raisonDe = support.raisonDe;
  var maintenantUs = support.maintenantUs;
  var bytesToBase64 = support.bytesToBase64;
  var VERTEX_SHADER = support.VERTEX_SHADER;
  var FRAGMENT_SHADER = support.FRAGMENT_SHADER;

  var MIME_WEBM = ['video/webm;codecs=vp8', 'video/webm'];
  var SEGMENTS_MAX = 3; /* le contrat impose 1 a 3 segments pour le repli */

  function createCapture(options) {
    var opts = options || {};
    var config = normaliserConfig(opts.config);
    var onError = typeof opts.onError === 'function' ? opts.onError : function () {};

    var ring = null;
    var fabrique = opts.createRing || (global.GFKillcamRing && global.GFKillcamRing.createRing);
    if (typeof fabrique === 'function') {
      try { ring = fabrique(); } catch (e) { ring = null; }
    }

    var contexte = null;      /* chaine WebGL et canvas 2D */
    var mode = 'none';        /* 'webcodecs' | 'mediarecorder' | 'none' */
    var vivant = false;
    var generation = 0;
    var erreurSignalee = false;
    var boucle = null;        /* setInterval de capture */
    var rotation = null;      /* setTimeout de rotation des segments */
    var encodeur = null;      /* VideoEncoder */
    var origineUs = 0;
    var numeroFrame = 0;
    var dernierTs = -1;
    var flux = null;          /* MediaStream du canvas 2D */
    var rec = null;           /* MediaRecorder courant */
    var recDebutUs = 0;
    var segmentPromesse = Promise.resolve();
    var resoudreSegment = null;

    /* --- Arret et erreurs ------------------------------------------------- */

    function arreterBoucle() {
      if (boucle) { global.clearInterval(boucle); boucle = null; }
      if (rotation) { global.clearTimeout(rotation); rotation = null; }
    }

    function libererFlux() {
      if (!flux) return;
      try {
        flux.getTracks().forEach(function (piste) { piste.stop(); });
      } catch (e) { /* flux deja ferme */ }
      flux = null;
    }

    function arreterSynchrone() {
      vivant = false;
      arreterBoucle();
      libererFlux();
      if (encodeur) {
        var enc = encodeur;
        encodeur = null;
        try { enc.close(); } catch (e) { /* encodeur deja ferme */ }
      }
      if (rec) {
        var enr = rec;
        rec = null;
        try { if (enr.state !== 'inactive') enr.stop(); } catch (e) { /* deja arrete */ }
      }
    }

    function signaler(raison, fatal) {
      if (fatal) arreterSynchrone();
      if (erreurSignalee) return;
      erreurSignalee = true;
      try { onError(String(raison)); } catch (e) { /* la page ne casse jamais */ }
    }

    /* --- Chaine de capture ------------------------------------------------ */

    function detruireContexte() {
      if (!contexte) return;
      try {
        if (contexte.texture && contexte.texture.dispose) contexte.texture.dispose();
        if (contexte.cible && contexte.cible.dispose) contexte.cible.dispose();
        if (contexte.material && contexte.material.dispose) contexte.material.dispose();
        if (contexte.geometrie && contexte.geometrie.dispose) contexte.geometrie.dispose();
        if (contexte.renderer) {
          contexte.renderer.dispose();
          /* Libere le contexte WebGL tout de suite : CEF en plafonne le nombre
             par page, et setConfig en cree un nouveau a chaque changement. */
          if (typeof contexte.renderer.forceContextLoss === 'function') contexte.renderer.forceContextLoss();
        }
        if (contexte.brut && contexte.brut.parentNode) contexte.brut.parentNode.removeChild(contexte.brut);
      } catch (e) { /* nettoyage au mieux */ }
      contexte = null;
    }

    function creerContexte() {
      if (contexte) return contexte;
      var trois = global.THREE;
      if (!trois) throw new Error('three.js absent');
      if (typeof trois.CfxTexture !== 'function') throw new Error('THREE.CfxTexture absent');
      if (!global.document || !global.document.body) throw new Error('DOM indisponible');
      if (!ring) throw new Error('anneau indisponible');

      var largeur = config.width;
      var hauteur = config.height;

      var texture = new trois.CfxTexture();
      texture.needsUpdate = true;
      var material = new trois.ShaderMaterial({
        uniforms: { tDiffuse: { value: texture } },
        vertexShader: VERTEX_SHADER,
        fragmentShader: FRAGMENT_SHADER
      });
      var geometrie = new trois.PlaneBufferGeometry(2, 2);
      var scene = new trois.Scene();
      scene.add(new trois.Mesh(geometrie, material));
      var camera = new trois.OrthographicCamera(-1, 1, 1, -1, 0, 1);
      var cible = new trois.WebGLRenderTarget(largeur, hauteur, {
        minFilter: trois.LinearFilter,
        magFilter: trois.LinearFilter,
        format: trois.RGBAFormat,
        depthBuffer: false,
        stencilBuffer: false
      });

      var renderer = new trois.WebGLRenderer({ antialias: false, alpha: false, preserveDrawingBuffer: false });
      renderer.autoClear = false;
      renderer.setSize(largeur, hauteur, false);
      var brut = renderer.domElement;
      brut.style.display = 'none';
      brut.style.pointerEvents = 'none';
      global.document.body.appendChild(brut);

      var frameCanvas = global.document.createElement('canvas');
      frameCanvas.width = largeur;
      frameCanvas.height = hauteur;
      var frameCtx = frameCanvas.getContext('2d', { alpha: false });
      if (!frameCtx) throw new Error('contexte 2D indisponible');
      var imageData = frameCtx.createImageData(largeur, hauteur);
      var pixels = new Uint8Array(largeur * hauteur * 4);

      contexte = {
        renderer: renderer,
        scene: scene,
        camera: camera,
        cible: cible,
        texture: texture,
        material: material,
        geometrie: geometrie,
        brut: brut,
        frameCanvas: frameCanvas,
        frameCtx: frameCtx,
        imageData: imageData,
        pixels: pixels,
        largeur: largeur,
        hauteur: hauteur
      };
      return contexte;
    }

    /* Une frame : rendu dans la cible WebGL, lecture des pixels, canvas 2D. */
    function dessinerFrame() {
      var c = contexte;
      if (!c) return null;
      c.renderer.clear();
      c.renderer.render(c.scene, c.camera, c.cible, true);
      c.renderer.readRenderTargetPixels(c.cible, 0, 0, c.largeur, c.hauteur, c.pixels);

      var donnees = c.imageData.data;
      var pixels = c.pixels;
      for (var i = 0; i < pixels.length; i += 4) {
        donnees[i] = pixels[i];
        donnees[i + 1] = pixels[i + 1];
        donnees[i + 2] = pixels[i + 2];
        donnees[i + 3] = 255;
      }
      c.frameCtx.putImageData(c.imageData, 0, 0);
      return c.frameCanvas;
    }

    /* --- Encodage WebCodecs ----------------------------------------------- */

    function configVideo() {
      return {
        codec: 'vp8',
        width: config.width,
        height: config.height,
        framerate: config.fps,
        bitrate: config.bitrate
      };
    }

    function recevoirChunk(chunk, gen) {
      if (gen !== generation || !ring) return;
      try {
        var donnees = new Uint8Array(chunk.byteLength);
        chunk.copyTo(donnees);
        ring.push({
          timestampUs: origineUs + Math.round(Number(chunk.timestamp) || 0),
          keyFrame: chunk.type === 'key',
          data: donnees
        });
      } catch (e) {
        signaler('chunk encode illisible : ' + raisonDe(e), false);
      }
    }

    function demarrerWebCodecs() {
      if (typeof global.VideoEncoder !== 'function' || typeof global.VideoFrame !== 'function') {
        return Promise.resolve(false);
      }
      var cfg = configVideo();
      var verification;
      if (typeof global.VideoEncoder.isConfigSupported === 'function') {
        verification = global.VideoEncoder.isConfigSupported(cfg).then(function (resultat) {
          return !!(resultat && resultat.supported);
        }, function () {
          return false;
        });
      } else {
        verification = Promise.resolve(true);
      }
      return verification.then(function (possible) {
        if (!possible) return false;
        var gen = generation;
        try {
          encodeur = new global.VideoEncoder({
            output: function (chunk) { recevoirChunk(chunk, gen); },
            error: function (erreur) {
              signaler('encodeur video : ' + raisonDe(erreur), true);
            }
          });
          encodeur.configure(cfg);
        } catch (e) {
          encodeur = null;
          return false;
        }
        return true;
      });
    }

    function encoderFrame(canvas) {
      if (!encodeur) return;
      if (typeof encodeur.state === 'string' && encodeur.state !== 'configured') return;
      if (typeof encodeur.encodeQueueSize === 'number' && encodeur.encodeQueueSize > config.fps * 4) {
        return; /* l encodeur ne suit pas : on saute une frame plutot que de la perdre en file */
      }
      var relatif = maintenantUs() - origineUs;
      var ts = relatif > dernierTs ? relatif : dernierTs + 1;
      dernierTs = ts;
      var cle = numeroFrame % config.fps === 0; /* keyframe chaque seconde */
      var image = null;
      try {
        image = new global.VideoFrame(canvas, { timestamp: ts });
        encodeur.encode(image, { keyFrame: cle });
        numeroFrame += 1;
      } catch (e) {
        signaler('encodage impossible : ' + raisonDe(e), true);
      } finally {
        if (image && typeof image.close === 'function') image.close();
      }
    }

    /* --- Repli MediaRecorder ---------------------------------------------- */

    function choisirType() {
      if (typeof global.MediaRecorder !== 'function') return '';
      if (typeof global.MediaRecorder.isTypeSupported !== 'function') return 'video/webm';
      for (var i = 0; i < MIME_WEBM.length; i += 1) {
        if (global.MediaRecorder.isTypeSupported(MIME_WEBM[i])) return MIME_WEBM[i];
      }
      return '';
    }

    function publierSegment(morceaux, debutUs) {
      if (!ring || !morceaux || morceaux.length === 0) return Promise.resolve();
      var total = 0;
      for (var i = 0; i < morceaux.length; i += 1) total += morceaux[i].size || 0;
      if (total <= 0) return Promise.resolve();
      var tampon = new Uint8Array(total);
      var position = 0;
      var chaine = Promise.resolve();
      morceaux.forEach(function (blob) {
        chaine = chaine.then(function () {
          return blob.arrayBuffer().then(function (donnees) {
            var octets = new Uint8Array(donnees);
            tampon.set(octets, position);
            position += octets.length;
          });
        });
      });
      return chaine.then(function () {
        ring.push({ timestampUs: debutUs, keyFrame: true, data: tampon });
      });
    }

    function ouvrirSegment() {
      if (!vivant || !flux) return;
      var type = choisirType();
      if (!type) {
        signaler('MediaRecorder indisponible', true);
        return;
      }
      var enregistreur;
      var morceaux = [];
      try {
        enregistreur = new global.MediaRecorder(flux, {
          mimeType: type,
          videoBitsPerSecond: config.bitrate
        });
      } catch (e) {
        signaler('MediaRecorder indisponible : ' + raisonDe(e), true);
        return;
      }
      rec = enregistreur;
      recDebutUs = maintenantUs();
      segmentPromesse = new Promise(function (resolve) { resoudreSegment = resolve; });
      enregistreur.ondataavailable = function (evenement) {
        if (evenement && evenement.data && evenement.data.size > 0) morceaux.push(evenement.data);
      };
      enregistreur.onerror = function (evenement) {
        signaler('MediaRecorder : ' + raisonDe(evenement && evenement.error ? evenement.error : evenement), true);
      };
      enregistreur.onstop = function () {
        var debut = recDebutUs;
        var resolve = resoudreSegment;
        resoudreSegment = null;
        if (rec === enregistreur) rec = null;
        publierSegment(morceaux, debut).then(function () {
          if (resolve) resolve();
        }, function () {
          if (resolve) resolve();
        });
      };
      try {
        enregistreur.start();
      } catch (e) {
        signaler('demarrage de l enregistreur impossible : ' + raisonDe(e), true);
      }
    }

    function fermerSegment() {
      var enregistreur = rec;
      if (!enregistreur) return segmentPromesse || Promise.resolve();
      rec = null;
      var attente = segmentPromesse || Promise.resolve();
      try {
        if (enregistreur.state !== 'inactive') enregistreur.stop();
      } catch (e) { /* deja arrete */ }
      return attente;
    }

    function planifierRotation() {
      if (!vivant) return;
      if (rotation) global.clearTimeout(rotation);
      rotation = global.setTimeout(function () {
        rotation = null;
        if (!vivant) return;
        fermerSegment().then(function () {
          if (!vivant) return;
          ouvrirSegment();
          planifierRotation();
        });
      }, config.segmentMs);
    }

    function demarrerMediaRecorder() {
      if (!choisirType()) return false;
      var c = creerContexte();
      if (typeof c.frameCanvas.captureStream !== 'function') return false;
      try {
        flux = c.frameCanvas.captureStream(config.fps);
      } catch (e) {
        flux = null;
        return false;
      }
      if (!flux || typeof flux.getVideoTracks !== 'function' || flux.getVideoTracks().length === 0) {
        libererFlux();
        return false;
      }
      ouvrirSegment();
      planifierRotation();
      return true;
    }

    /* --- Boucle de capture ------------------------------------------------- */

    function tic() {
      if (!vivant || !contexte) return;
      try {
        var canvas = dessinerFrame();
        if (!canvas) return;
        if (ring) ring.prune(maintenantUs(), config.ringMs * 1000);
        if (mode === 'webcodecs') encoderFrame(canvas);
      } catch (e) {
        signaler('capture : ' + raisonDe(e), true);
      }
    }

    function demarrerBoucle() {
      /* ne touche pas a la rotation des segments, armee par demarrerMediaRecorder */
      if (boucle) { global.clearInterval(boucle); boucle = null; }
      var periode = Math.max(1, Math.round(1000 / config.fps));
      boucle = global.setInterval(tic, periode);
      tic();
    }

    /* --- Interface publique ------------------------------------------------ */

    function demarrer() {
      var attente = vivant ? arreter() : Promise.resolve(true);
      return attente.then(function () {
        generation += 1;
        erreurSignalee = false;
        mode = 'none';
        numeroFrame = 0;
        dernierTs = -1;
        if (ring) ring.clear(); /* 'start' vide l anneau */
        try {
          creerContexte();
        } catch (e) {
          signaler('capture indisponible : ' + raisonDe(e), true);
          return false;
        }
        origineUs = maintenantUs();
        vivant = true;
        return demarrerWebCodecs().then(function (choisi) {
          if (!vivant) return false;
          if (choisi) {
            mode = 'webcodecs';
          } else if (demarrerMediaRecorder()) {
            mode = 'mediarecorder';
          } else {
            signaler('aucun encodeur video disponible', true);
            return false;
          }
          demarrerBoucle();
          return true;
        });
      });
    }

    /* 'stop' arrete l encodage mais garde l anneau : le tueur peut mourir juste apres. */
    function arreter() {
      var etaitVivant = vivant;
      vivant = false;
      arreterBoucle();
      var attente = Promise.resolve();
      if (encodeur) {
        var enc = encodeur;
        encodeur = null;
        attente = new Promise(function (resolve) {
          var fini = false;
          var terminer = function () {
            if (fini) return;
            fini = true;
            try { enc.close(); } catch (e) { /* deja ferme */ }
            resolve();
          };
          if (!etaitVivant) { terminer(); return; }
          try {
            Promise.resolve(enc.flush()).then(terminer, terminer);
          } catch (e) {
            terminer();
          }
        });
      }
      if (mode === 'mediarecorder') {
        attente = attente.then(function () { return fermerSegment(); });
      }
      return attente.then(function () {
        libererFlux();
        return true;
      });
    }

    function clip(durationMs) {
      var duree = Math.round(Number(durationMs));
      if (!isFinite(duree) || duree <= 0) duree = 8000;
      var dureeUs = duree * 1000;
      if (!ring) return Promise.resolve({ ok: false, reason: 'anneau indisponible' });
      if (mode === 'none') return Promise.resolve({ ok: false, reason: 'aucun encodeur actif' });

      if (mode === 'webcodecs') {
        var attente = Promise.resolve();
        if (encodeur) {
          attente = Promise.resolve(encodeur.flush()).then(function () { return null; }, function () {
            return null; /* chunk perdu, l anneau suffit */
          });
        }
        return attente.then(function () {
          var morceaux = ring.select(maintenantUs(), dureeUs, config.ringMs * 1000);
          if (!morceaux.length) return { ok: false, reason: 'anneau vide' };
          var webm = global.GFKillcamWebm;
          if (!webm || typeof webm.buildWebm !== 'function') {
            return { ok: false, reason: 'muxeur webm absent' };
          }
          var octets;
          try {
            octets = webm.buildWebm(morceaux, {
              width: config.width,
              height: config.height,
              fps: config.fps
            });
          } catch (e) {
            return { ok: false, reason: 'muxage impossible : ' + raisonDe(e) };
          }
          var base64;
          try {
            base64 = bytesToBase64(octets);
          } catch (e) {
            return { ok: false, reason: 'encodage base64 impossible : ' + raisonDe(e) };
          }
          if (config.maxClipChars && base64.length > config.maxClipChars) {
            return { ok: false, reason: 'clip trop volumineux' };
          }
          return { ok: true, segments: [base64] };
        });
      }

      /* Repli : fermer le segment courant pour inclure les dernieres secondes. */
      return fermerSegment().then(function () {
        var morceaux = ring.select(maintenantUs(), dureeUs, config.ringMs * 1000);
        var gardes = morceaux.slice(-SEGMENTS_MAX);
        if (vivant) {
          ouvrirSegment();
          planifierRotation();
        }
        if (!gardes.length) return { ok: false, reason: 'anneau vide' };
        try {
          return {
            ok: true,
            segments: gardes.map(function (morceau) { return bytesToBase64(morceau.data); })
          };
        } catch (e) {
          return { ok: false, reason: 'encodage base64 impossible : ' + raisonDe(e) };
        }
      });
    }

    function setConfig(brut) {
      var tailleAvant = config.width + 'x' + config.height;
      config = normaliserConfig(brut);
      var tailleApres = config.width + 'x' + config.height;
      if (contexte && tailleAvant !== tailleApres) {
        detruireContexte();
        if (vivant) demarrer();
      }
    }

    function dispose() {
      var attente = vivant ? arreter() : Promise.resolve(true);
      return attente.then(function () {
        detruireContexte();
        libererFlux();
        if (ring) ring.clear();
        mode = 'none';
        return true;
      });
    }

    return {
      setConfig: setConfig,
      start: demarrer,
      stop: arreter,
      clip: clip,
      mode: function () { return mode; },
      ringSize: function () { return ring ? ring.size() : 0; },
      dispose: dispose
    };
  }

  var api = {
    createCapture: createCapture,
    normaliserConfig: normaliserConfig,
    bytesToBase64: bytesToBase64
  };

  if (typeof module !== "undefined" && module.exports) module.exports = api;
  else global.GFKillcamCapture = api;
})(typeof globalThis !== "undefined" ? globalThis : this);
