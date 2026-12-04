/* Anneau de chunks encodes : module pur, sans DOM, testable sous Node.
   Un chunk vaut { timestampUs, keyFrame, data: Uint8Array }.
   push() horodate ; size() compte ; select(nowUs, durationUs, keepUs) purge
   les chunks plus vieux que keepUs puis renvoie la fenetre demandee, toujours
   a partir d'un keyframe. */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    root.GFKillcamRing = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  function estNombre(value) {
    return typeof value === 'number' && isFinite(value);
  }

  /* Copie validee d'un chunk : ni reference externe, ni donnee manquante. */
  function normaliser(chunk) {
    if (!chunk || typeof chunk !== 'object') return null;
    if (!estNombre(chunk.timestampUs) || chunk.timestampUs < 0) return null;
    var data = chunk.data;
    if (!data || typeof data.length !== 'number' || data.length === 0) return null;
    return {
      timestampUs: chunk.timestampUs,
      keyFrame: chunk.keyFrame === true,
      data: data
    };
  }

  function trier(chunks) {
    chunks.sort(function (a, b) { return a.timestampUs - b.timestampUs; });
  }

  function createRing() {
    var chunks = [];
    var ordonne = true;

    function push(chunk) {
      var propre = normaliser(chunk);
      if (propre === null) return false;
      if (chunks.length > 0 && propre.timestampUs < chunks[chunks.length - 1].timestampUs) {
        ordonne = false;
      }
      chunks.push(propre);
      return true;
    }

    function size() {
      return chunks.length;
    }

    function clear() {
      chunks.length = 0;
      ordonne = true;
    }

    /* Retire les chunks plus vieux que nowUs - keepUs. Renvoie le nombre retire. */
    function prune(nowUs, keepUs) {
      if (!estNombre(nowUs) || !estNombre(keepUs) || keepUs <= 0) return 0;
      var limite = nowUs - keepUs;
      var gardes = [];
      for (var i = 0; i < chunks.length; i++) {
        if (chunks[i].timestampUs >= limite) gardes.push(chunks[i]);
      }
      var retires = chunks.length - gardes.length;
      if (retires > 0) chunks = gardes;
      return retires;
    }

    /* Fenetre demandee. Le depart est le dernier keyframe anterieur ou egal a
       nowUs - durationUs ; sans keyframe anterieur, le premier keyframe de
       l'anneau ; sans aucun keyframe, aucune fenetre (rien n'est decodable). */
    function select(nowUs, durationUs, keepUs) {
      var now = estNombre(nowUs) && nowUs >= 0 ? nowUs : 0;
      var duree = estNombre(durationUs) && durationUs > 0 ? durationUs : 0;

      if (!ordonne) {
        trier(chunks);
        ordonne = true;
      }
      prune(now, keepUs);

      if (chunks.length === 0) return [];

      var cible = now - duree;
      var depart = -1;
      for (var i = 0; i < chunks.length; i++) {
        if (chunks[i].keyFrame && chunks[i].timestampUs <= cible) depart = i;
      }
      if (depart < 0) {
        for (var j = 0; j < chunks.length; j++) {
          if (chunks[j].keyFrame) { depart = j; break; }
        }
      }
      if (depart < 0) return [];

      return chunks.slice(depart);
    }

    function at(index) {
      return chunks[index];
    }

    return {
      push: push,
      size: size,
      clear: clear,
      prune: prune,
      select: select,
      at: at
    };
  }

  return { createRing: createRing };
});
