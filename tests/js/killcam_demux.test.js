'use strict';
// gf_killcam NUI : demultiplexage WebM (lireWebm), sans DOM.
// Lancer depuis la racine : node --test tests/js/killcam_demux.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const HTML = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_killcam', 'html');
const { buildWebm } = require(path.join(HTML, 'webm.js'));
const { lireWebm } = require(path.join(HTML, 'demux.js'));

const ID = {
  ebml: 0x1A45DFA3,
  docType: 0x4282,
  segment: 0x18538067,
  info: 0x1549A966,
  timecodeScale: 0x2AD7B1,
  duration: 0x4489,
  tracks: 0x1654AE6B,
  trackEntry: 0xAE,
  trackNumber: 0xD7,
  trackUid: 0x73C5,
  trackType: 0x83,
  codecId: 0x86,
  defaultDuration: 0x23E383,
  video: 0xE0,
  pixelWidth: 0xB0,
  pixelHeight: 0xBA,
  cluster: 0x1F43B675,
  timecode: 0xE7,
  simpleBlock: 0xA3,
  blockGroup: 0xA0,
  voidEl: 0xEC,
  cues: 0x1C53BB6B,
};

/* --- Ecriture EBML de test (fichiers construits a la main) ----------------- */

/* ID EBML : le nombre d octets suit la valeur, le marqueur est inclus. */
function octetsId(id) {
  let longueur = 1;
  while (longueur < 4 && id >= Math.pow(2, 8 * longueur)) longueur += 1;
  const sortie = [];
  for (let i = longueur - 1; i >= 0; i -= 1) {
    sortie.push(Math.floor(id / Math.pow(2, 8 * i)) & 0xFF);
  }
  return sortie;
}

/* Element : taille VINT sur 8 octets, ou taille inconnue (0x01 FF FF FF FF FF FF FF). */
function element(id, corps, tailleInconnue) {
  const charge = Buffer.from(corps || []);
  const entete = Buffer.alloc(8);
  entete[0] = 0x01;
  if (tailleInconnue) {
    entete.fill(0xFF, 1);
  } else {
    let reste = charge.length;
    for (let i = 7; i >= 1; i -= 1) {
      entete[i] = reste % 256;
      reste = Math.floor(reste / 256);
    }
  }
  return Buffer.concat([Buffer.from(octetsId(id)), entete, charge]);
}

function uint(valeur) {
  const octets = [];
  let reste = valeur;
  do {
    octets.unshift(reste % 256);
    reste = Math.floor(reste / 256);
  } while (reste > 0);
  return Buffer.from(octets);
}

function texte(valeur) {
  return Buffer.from(valeur, 'utf8');
}

function flottant(valeur) {
  const octets = Buffer.alloc(8);
  octets.writeDoubleBE(valeur, 0);
  return octets;
}

/* SimpleBlock : VINT de piste, timecode relatif signe sur 2 octets, drapeaux, donnees. */
function bloc(relatif, cle, octets, piste, drapeaux) {
  const entete = Buffer.alloc(4);
  entete[0] = 0x80 | (piste || 1);
  entete.writeInt16BE(relatif, 1);
  entete[3] = drapeaux !== undefined ? drapeaux : (cle ? 0x80 : 0x00);
  return element(ID.simpleBlock, Buffer.concat([entete, Buffer.from(octets)]));
}

function cluster(ms, blocs, tailleInconnue) {
  return element(ID.cluster, Buffer.concat([element(ID.timecode, uint(ms))].concat(blocs)),
    tailleInconnue === true);
}

function piste(numero, type, codec) {
  const enfants = [
    element(ID.trackNumber, uint(numero)),
    element(ID.trackUid, uint(numero)),
    element(ID.trackType, uint(type)),
    element(ID.codecId, texte(codec)),
  ];
  if (type === 1) {
    enfants.push(element(ID.defaultDuration, uint(33333333)));
    enfants.push(element(ID.video, Buffer.concat([
      element(ID.pixelWidth, uint(854)),
      element(ID.pixelHeight, uint(480)),
    ])));
  }
  return element(ID.trackEntry, Buffer.concat(enfants));
}

/* Fichier complet. Options : pistes, info (null = absent), clusters, elements
   (en tete du Segment), segmentInconnu, dureeMs. */
function fichier(options) {
  const o = options || {};
  const entete = element(ID.ebml, element(ID.docType, texte('webm')));
  const info = o.info === null ? [] : [o.info || element(ID.info, Buffer.concat([
    element(ID.timecodeScale, uint(1000000)),
    element(ID.duration, flottant(o.dureeMs !== undefined ? o.dureeMs : 1000)),
  ]))];
  const pistes = element(ID.tracks, Buffer.concat(o.pistes || [piste(1, 1, 'V_VP8')]));
  const segment = element(ID.segment,
    Buffer.concat(info.concat([pistes], o.elements || [], o.clusters || [])),
    o.segmentInconnu === true);
  return Buffer.concat([entete, segment]);
}

/* Images de test : 0, 33, 66... ms ; un keyframe toutes les 30 images. */
function imagesMs(nombre) {
  const liste = [];
  for (let i = 0; i < nombre; i += 1) {
    liste.push({ ms: i * 33, keyFrame: i % 30 === 0, data: new Uint8Array([i & 0xFF, 0x10, 0x20]) });
  }
  return liste;
}

/* Comme MediaRecorder : Segment et clusters de taille inconnue, un cluster par keyframe. */
function fichierMediaRecorder(images) {
  const clusters = [];
  let courant = null;
  for (const image of images) {
    if (courant === null || image.keyFrame) {
      courant = { ms: image.ms, blocs: [] };
      clusters.push(courant);
    }
    courant.blocs.push(bloc(image.ms - courant.ms, image.keyFrame, image.data));
  }
  return fichier({
    segmentInconnu: true,
    clusters: clusters.map((c) => cluster(c.ms, c.blocs, true)),
  });
}

/* --- Tests ----------------------------------------------------------------- */

test('aller-retour : les chunks de buildWebm sont relus a l identique', () => {
  const chunks = [];
  for (let i = 0; i < 96; i += 1) {
    chunks.push({
      timestampUs: Math.round(i * (1000000 / 24)),
      keyFrame: i % 24 === 0,
      data: new Uint8Array([i & 0xFF, (i * 7) & 0xFF, 0x80, 0x01, i % 5]),
    });
  }
  const lu = lireWebm(buildWebm(chunks, { width: 854, height: 480, fps: 24 }));

  assert.equal(lu.chunks.length, chunks.length);
  for (let i = 0; i < chunks.length; i += 1) {
    assert.equal(lu.chunks[i].keyFrame, chunks[i].keyFrame, 'drapeau ' + i);
    assert.deepEqual(Array.from(lu.chunks[i].data), Array.from(chunks[i].data), 'donnees ' + i);
    // Le muxeur arrondit a la milliseconde (TimecodeScale = 1 ms).
    assert.equal(lu.chunks[i].timestampUs, Math.round(chunks[i].timestampUs / 1000) * 1000,
      'horodatage ' + i);
  }
});

test('metadonnees : largeur, hauteur, fps et duree lues dans l en-tete', () => {
  const lu = lireWebm(buildWebm(chunksSerie(48), { width: 854, height: 480, fps: 24 }));
  assert.equal(lu.width, 854);
  assert.equal(lu.height, 480);
  assert.equal(lu.fps, 24);
  assert.equal(lu.durationMs, 2000);
});

function chunksSerie(nombre) {
  const liste = [];
  for (let i = 0; i < nombre; i += 1) {
    liste.push({
      timestampUs: Math.round(i * (1000000 / 24)),
      keyFrame: i % 24 === 0,
      data: new Uint8Array([i & 0xFF, 0x01]),
    });
  }
  return liste;
}

test('clusters : ecart de plus de 32 s entre deux images, horodatages absolus', () => {
  const chunks = [
    { timestampUs: 0, keyFrame: true, data: new Uint8Array([1]) },
    { timestampUs: 1000000, keyFrame: false, data: new Uint8Array([2]) },
    { timestampUs: 40000000, keyFrame: false, data: new Uint8Array([3]) },
    { timestampUs: 40033000, keyFrame: true, data: new Uint8Array([4]) },
  ];
  const lu = lireWebm(buildWebm(chunks, { width: 854, height: 480, fps: 30 }));
  assert.deepEqual(lu.chunks.map((c) => c.timestampUs), [0, 1000000, 40000000, 40033000]);
  assert.deepEqual(lu.chunks.map((c) => c.keyFrame), [true, false, false, true]);
});

test('tailles inconnues : Segment et clusters annonces sans taille (MediaRecorder)', () => {
  const images = imagesMs(70);
  const lu = lireWebm(fichierMediaRecorder(images));
  assert.equal(lu.chunks.length, images.length);
  for (let i = 0; i < images.length; i += 1) {
    assert.equal(lu.chunks[i].timestampUs, images[i].ms * 1000, 'horodatage ' + i);
    assert.equal(lu.chunks[i].keyFrame, images[i].keyFrame, 'drapeau ' + i);
    assert.deepEqual(Array.from(lu.chunks[i].data), Array.from(images[i].data), 'donnees ' + i);
  }
});

test('timecode relatif signe (int16) : un bloc place avant le timecode de son cluster', () => {
  const lu = lireWebm(fichier({
    clusters: [cluster(1000, [
      bloc(0, true, [1]),
      bloc(-5, false, [2]),
    ])],
  }));
  assert.deepEqual(lu.chunks.map((c) => c.timestampUs), [1000000, 995000]);
});

test('elements inconnus ignores : Void dans le Segment et Cues en fin de fichier', () => {
  const images = imagesMs(4);
  const lu = lireWebm(fichier({
    elements: [element(ID.voidEl, Buffer.alloc(6))],
    clusters: [cluster(0, images.map((im) => bloc(im.ms, im.keyFrame, im.data)))]
      .concat([element(ID.cues, Buffer.alloc(3))]),
  }));
  assert.equal(lu.chunks.length, 4);
  assert.equal(lu.chunks[0].keyFrame, true);
});

test('duree absente de l en-tete : deduite de la derniere image et de la cadence', () => {
  const images = imagesMs(30);
  const lu = lireWebm(fichier({
    info: null,
    clusters: [cluster(0, images.map((im) => bloc(im.ms, im.keyFrame, im.data)))],
  }));
  assert.equal(lu.fps, 30);
  // Derniere image a 29 * 33 = 957 ms, plus une image de 33 ms.
  assert.equal(lu.durationMs, 957 + 33);
});

test('piste non video ignoree : les blocs d une autre piste ne sont pas des images', () => {
  const lu = lireWebm(fichier({
    pistes: [piste(1, 1, 'V_VP8'), piste(2, 2, 'A_OPUS')],
    clusters: [cluster(0, [
      bloc(0, true, [1], 1),
      bloc(0, true, [9, 9], 2),
      bloc(33, false, [2], 1),
    ])],
  }));
  assert.deepEqual(lu.chunks.map((c) => Array.from(c.data)), [[1], [2]]);
});

test('entree invalide : octets absents, vides ou pas un Uint8Array', () => {
  assert.throws(() => lireWebm(undefined), /webm: octets attendus/);
  assert.throws(() => lireWebm([0x1A, 0x45]), /webm: octets attendus/);
  assert.throws(() => lireWebm(new Uint8Array(0)), /webm: fichier vide/);
});

test('entree invalide : en-tete EBML absent ou identifiant invalide', () => {
  assert.throws(() => lireWebm(new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8])), /webm: .*EBML/);
  assert.throws(() => lireWebm(new Uint8Array([0, 0, 0, 0, 0, 0, 0, 0])), /webm: .*EBML/);
});

test('entree invalide : fichier tronque, un element depasse son conteneur', () => {
  const complet = buildWebm(chunksSerie(48), { width: 854, height: 480, fps: 24 });
  assert.throws(() => lireWebm(complet.subarray(0, complet.length - 10)), /webm: .*depasse/);
});

test('entree invalide : aucune piste video', () => {
  assert.throws(() => lireWebm(fichier({
    pistes: [piste(2, 2, 'A_OPUS')],
    clusters: [cluster(0, [bloc(0, true, [1], 2)])],
  })), /webm: aucune piste video/);
});

test('entree invalide : codec video autre que V_VP8', () => {
  assert.throws(() => lireWebm(fichier({
    pistes: [piste(1, 1, 'V_VP9')],
    clusters: [cluster(0, [bloc(0, true, [1])])],
  })), /V_VP8/);
});

test('entree invalide : aucune image video', () => {
  assert.throws(() => lireWebm(fichier({ clusters: [cluster(0, [])] })), /webm: aucune image/);
});

test('entree invalide : la premiere image n est pas une image cle', () => {
  assert.throws(() => lireWebm(fichier({
    clusters: [cluster(0, [bloc(0, false, [1]), bloc(33, true, [2])])],
  })), /webm: la premiere image n est pas une image cle/);
});

test('entree invalide : lacing sur un bloc refuse, jamais decoupe a tort', () => {
  assert.throws(() => lireWebm(fichier({
    clusters: [cluster(0, [bloc(0, true, [1, 2, 3], 1, 0x82)])],
  })), /webm: lacing non pris en charge/);
});

test('entree invalide : BlockGroup refuse, jamais ignore en silence', () => {
  const groupe = element(ID.blockGroup, element(0xA1, Buffer.from([0x81, 0, 0, 0, 9])));
  assert.throws(() => lireWebm(fichier({
    clusters: [cluster(0, [bloc(0, true, [1]), groupe])],
  })), /webm: BlockGroup non pris en charge/);
});

test('entree invalide : bloc avant le timecode de son cluster', () => {
  const sansTimecode = element(ID.cluster, bloc(0, true, [1]));
  assert.throws(() => lireWebm(fichier({ clusters: [sansTimecode] })),
    /webm: bloc sans timecode de cluster/);
});

test('les donnees rendues sont des copies detachees du fichier', () => {
  const octets = buildWebm(chunksSerie(2), { width: 854, height: 480, fps: 24 });
  const lu = lireWebm(octets);
  const copie = Array.from(lu.chunks[0].data);
  octets.fill(0);
  assert.deepEqual(Array.from(lu.chunks[0].data), copie);
});
