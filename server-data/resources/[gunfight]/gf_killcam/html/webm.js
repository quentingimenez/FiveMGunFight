/* Muxeur WebM minimal : module pur, sans DOM, testable sous Node.
   buildWebm(chunks, options) -> Uint8Array. chunks : { timestampUs, keyFrame,
   data: Uint8Array }, horodatages relatifs au premier chunk. Segment de taille
   inconnue et clusters ouverts a chaque keyframe, comme MediaRecorder. */
(function (root, factory) {
  'use strict';
  var api = factory();
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  } else {
    root.GFKillcamWebm = api;
  }
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  var ID = {
    ebml: 0x1A45DFA3,
    ebmlVersion: 0x4286,
    ebmlReadVersion: 0x42F7,
    ebmlMaxIdLength: 0x42F2,
    ebmlMaxSizeLength: 0x42F3,
    docType: 0x4282,
    docTypeVersion: 0x4287,
    docTypeReadVersion: 0x4285,
    segment: 0x18538067,
    info: 0x1549A966,
    timecodeScale: 0x2AD7B1,
    muxingApp: 0x4D80,
    writingApp: 0x5741,
    duration: 0x4489,
    tracks: 0x1654AE6B,
    trackEntry: 0xAE,
    trackNumber: 0xD7,
    trackUid: 0x73C5,
    trackType: 0x83,
    flagLacing: 0x9C,
    codecId: 0x86,
    defaultDuration: 0x23E383,
    video: 0xE0,
    pixelWidth: 0xB0,
    pixelHeight: 0xBA,
    cluster: 0x1F43B675,
    timecode: 0xE7,
    simpleBlock: 0xA3
  };

  var TIMECODE_SCALE = 1000000;   /* 1 tick = 1 ms */
  var MAX_RELATIVE_MS = 32767;    /* timecode relatif d'un SimpleBlock : int16 */

  function estNombre(value) {
    return typeof value === 'number' && isFinite(value);
  }

  function estEntierPositif(value) {
    return estNombre(value) && value > 0;
  }

  /* --- Ecriture EBML ------------------------------------------------------ */

  function pousser(cible, source) {
    for (var i = 0; i < source.length; i++) cible.push(source[i]);
  }

  function ecrireId(cible, id) {
    var octets = id < 0x100 ? 1 : id < 0x10000 ? 2 : id < 0x1000000 ? 3 : 4;
    for (var i = octets - 1; i >= 0; i--) {
      cible.push((id >>> (i * 8)) & 0xFF);
    }
  }

  /* VINT de taille : 1 a 8 octets, marqueur dans le premier octet. */
  function ecrireVint(cible, valeur) {
    var octets = 1;
    while (octets < 8 && valeur >= Math.pow(2, 7 * octets) - 1) octets++;
    var total = valeur + Math.pow(2, 7 * octets);
    var tampon = new Array(octets);
    for (var i = octets - 1; i >= 0; i--) {
      tampon[i] = total % 256;
      total = Math.floor(total / 256);
    }
    for (var j = 0; j < octets; j++) cible.push(tampon[j]);
  }

  function ecrireTailleInconnue(cible) {
    cible.push(0x01);
    for (var i = 0; i < 7; i++) cible.push(0xFF);
  }

  function ecrireUInt(cible, valeur) {
    var nombre = Math.max(0, Math.floor(valeur));
    var octets = 1;
    while (octets < 8 && nombre >= Math.pow(2, 8 * octets)) octets++;
    var tampon = new Array(octets);
    for (var i = octets - 1; i >= 0; i--) {
      tampon[i] = nombre % 256;
      nombre = Math.floor(nombre / 256);
    }
    for (var j = 0; j < octets; j++) cible.push(tampon[j]);
  }

  function ecrireFloat(cible, valeur) {
    var tampon = new ArrayBuffer(8);
    new DataView(tampon).setFloat64(0, valeur, false);
    var octets = new Uint8Array(tampon);
    for (var i = 0; i < octets.length; i++) cible.push(octets[i]);
  }

  function ecrireString(cible, texte) {
    var valeur = String(texte);
    for (var i = 0; i < valeur.length; i++) {
      var code = valeur.charCodeAt(i);
      if (code < 0x80) {
        cible.push(code);
      } else if (code < 0x800) {
        cible.push(0xC0 | (code >> 6));
        cible.push(0x80 | (code & 0x3F));
      } else {
        cible.push(0xE0 | (code >> 12));
        cible.push(0x80 | ((code >> 6) & 0x3F));
        cible.push(0x80 | (code & 0x3F));
      }
    }
  }

  function element(id, contenu) {
    var sortie = [];
    ecrireId(sortie, id);
    ecrireVint(sortie, contenu.length);
    pousser(sortie, contenu);
    return sortie;
  }

  function elementUInt(id, valeur) {
    var contenu = [];
    ecrireUInt(contenu, valeur);
    return element(id, contenu);
  }

  function elementString(id, texte) {
    var contenu = [];
    ecrireString(contenu, texte);
    return element(id, contenu);
  }

  /* --- Muxage ------------------------------------------------------------- */

  function normaliserChunks(chunks) {
    if (!chunks || typeof chunks.length !== 'number' || chunks.length === 0) {
      throw new Error('webm: aucun chunk a muxer');
    }
    var liste = [];
    for (var i = 0; i < chunks.length; i++) {
      var chunk = chunks[i];
      if (!chunk || typeof chunk !== 'object') {
        throw new Error('webm: chunk invalide a l index ' + i);
      }
      if (!estNombre(chunk.timestampUs) || chunk.timestampUs < 0) {
        throw new Error('webm: horodatage invalide a l index ' + i);
      }
      if (!chunk.data || typeof chunk.data.length !== 'number' || chunk.data.length === 0) {
        throw new Error('webm: donnees absentes a l index ' + i);
      }
      liste.push({
        timestampUs: chunk.timestampUs,
        keyFrame: chunk.keyFrame === true,
        data: chunk.data
      });
    }
    liste.sort(function (a, b) { return a.timestampUs - b.timestampUs; });
    return liste;
  }

  function blocsRelatifs(liste) {
    var base = liste[0].timestampUs;
    var blocs = [];
    var dernier = 0;
    for (var i = 0; i < liste.length; i++) {
      var ms = Math.round((liste[i].timestampUs - base) / 1000);
      if (ms < 0) ms = 0;
      if (ms < dernier) ms = dernier;
      dernier = ms;
      blocs.push({ ms: ms, keyFrame: liste[i].keyFrame, data: liste[i].data });
    }
    return blocs;
  }

  function regrouper(blocs) {
    var clusters = [];
    var courant = null;
    for (var i = 0; i < blocs.length; i++) {
      var bloc = blocs[i];
      var nouveau = courant === null ||
        (bloc.keyFrame && courant.blocks.length > 0) ||
        (bloc.ms - courant.ms > MAX_RELATIVE_MS);
      if (nouveau) {
        courant = { ms: bloc.ms, blocks: [] };
        clusters.push(courant);
      }
      courant.blocks.push({
        relatif: bloc.ms - courant.ms,
        keyFrame: bloc.keyFrame,
        data: bloc.data
      });
    }
    return clusters;
  }

  function simpleBlock(bloc) {
    var contenu = [0x81]; /* numero de track 1, en VINT */
    var relatif = bloc.relatif & 0xFFFF;
    contenu.push((relatif >> 8) & 0xFF);
    contenu.push(relatif & 0xFF);
    contenu.push(bloc.keyFrame ? 0x80 : 0x00);
    pousser(contenu, bloc.data);
    return element(ID.simpleBlock, contenu);
  }

  function clusterElement(cluster) {
    var contenu = elementUInt(ID.timecode, cluster.ms);
    for (var i = 0; i < cluster.blocks.length; i++) {
      pousser(contenu, simpleBlock(cluster.blocks[i]));
    }
    return element(ID.cluster, contenu);
  }

  function enteteEbml() {
    var contenu = [];
    pousser(contenu, elementUInt(ID.ebmlVersion, 1));
    pousser(contenu, elementUInt(ID.ebmlReadVersion, 1));
    pousser(contenu, elementUInt(ID.ebmlMaxIdLength, 4));
    pousser(contenu, elementUInt(ID.ebmlMaxSizeLength, 8));
    pousser(contenu, elementString(ID.docType, 'webm'));
    pousser(contenu, elementUInt(ID.docTypeVersion, 2));
    pousser(contenu, elementUInt(ID.docTypeReadVersion, 2));
    return element(ID.ebml, contenu);
  }

  function infoElement(dureeMs) {
    var contenu = [];
    pousser(contenu, elementUInt(ID.timecodeScale, TIMECODE_SCALE));
    pousser(contenu, elementString(ID.muxingApp, 'gf_killcam'));
    pousser(contenu, elementString(ID.writingApp, 'gf_killcam'));
    var duree = [];
    ecrireFloat(duree, dureeMs);
    pousser(contenu, element(ID.duration, duree));
    return element(ID.info, contenu);
  }

  function tracksElement(largeur, hauteur, fps) {
    var video = [];
    pousser(video, elementUInt(ID.pixelWidth, largeur));
    pousser(video, elementUInt(ID.pixelHeight, hauteur));

    var entree = [];
    pousser(entree, elementUInt(ID.trackNumber, 1));
    pousser(entree, elementUInt(ID.trackUid, 1));
    pousser(entree, elementUInt(ID.trackType, 1));
    pousser(entree, elementUInt(ID.flagLacing, 0));
    pousser(entree, elementString(ID.codecId, 'V_VP8'));
    pousser(entree, elementUInt(ID.defaultDuration, Math.round(1000000000 / fps)));
    pousser(entree, element(ID.video, video));

    return element(ID.tracks, element(ID.trackEntry, entree));
  }

  /* Construit le WebM complet. options : { width, height, fps }. */
  function buildWebm(chunks, options) {
    var liste = normaliserChunks(chunks);
    var opts = options && typeof options === 'object' ? options : {};
    var largeur = estEntierPositif(opts.width) ? Math.round(opts.width) : 854;
    var hauteur = estEntierPositif(opts.height) ? Math.round(opts.height) : 480;
    var fps = estEntierPositif(opts.fps) ? Math.round(opts.fps) : 24;

    var blocs = blocsRelatifs(liste);
    var clusters = regrouper(blocs);
    var dureeMs = blocs[blocs.length - 1].ms + Math.round(1000 / fps);

    var sortie = [];
    pousser(sortie, enteteEbml());

    var segment = [];
    ecrireId(segment, ID.segment);
    ecrireTailleInconnue(segment);
    pousser(segment, infoElement(dureeMs));
    pousser(segment, tracksElement(largeur, hauteur, fps));
    for (var i = 0; i < clusters.length; i++) {
      pousser(segment, clusterElement(clusters[i]));
    }
    pousser(sortie, segment);

    return new Uint8Array(sortie);
  }

  return { buildWebm: buildWebm };
});
