'use strict';
// gf_killcam NUI : anneau des chunks encodes, sans DOM.
// Lancer depuis la racine : node --test tests/js/killcam_ring.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const RING_JS = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_killcam', 'html', 'ring.js');
const { createRing } = require(RING_JS);

const MS = 1000; /* microsecondes par milliseconde */

function chunk(timestampUs, keyFrame) {
  return { timestampUs, keyFrame, data: new Uint8Array([1, 2, 3]) };
}

/* spec : [[milliseconde, keyframe], ...] */
function remplir(spec) {
  const ring = createRing();
  for (const [ms, cle] of spec) ring.push(chunk(ms * MS, cle));
  return ring;
}

function horodatages(liste) {
  return liste.map((c) => c.timestampUs / MS);
}

test('expose createRing', () => {
  assert.equal(typeof createRing, 'function');
  const ring = createRing();
  for (const nom of ['push', 'size', 'select', 'clear']) {
    assert.equal(typeof ring[nom], 'function', nom);
  }
});

test('un anneau vide ne renvoie aucune fenetre', () => {
  const ring = createRing();
  assert.equal(ring.size(), 0);
  assert.deepEqual(ring.select(10000 * MS, 8000 * MS, 30000 * MS), []);
});

test('push refuse les chunks invalides', () => {
  const ring = createRing();
  const invalides = [
    null,
    undefined,
    42,
    {},
    { timestampUs: 0 },
    { timestampUs: -1, keyFrame: true, data: new Uint8Array([1]) },
    { timestampUs: NaN, keyFrame: true, data: new Uint8Array([1]) },
    { timestampUs: 0, keyFrame: true, data: new Uint8Array(0) },
    { timestampUs: 0, keyFrame: true, data: null },
    { timestampUs: '0', keyFrame: true, data: new Uint8Array([1]) },
  ];
  for (const valeur of invalides) {
    assert.equal(ring.push(valeur), false, String(valeur));
  }
  assert.equal(ring.size(), 0);
});

test('size compte les chunks et clear les oublie', () => {
  const ring = createRing();
  ring.push(chunk(0, true));
  ring.push(chunk(1000 * MS, false));
  assert.equal(ring.size(), 2);
  ring.clear();
  assert.equal(ring.size(), 0);
  assert.deepEqual(ring.select(5000 * MS, 1000 * MS, 60000 * MS), []);
});

test('le depart est le dernier keyframe anterieur ou egal au debut demande', () => {
  const ring = remplir([[0, true], [1000, false], [2000, true], [3000, false], [4000, false]]);
  const liste = ring.select(5000 * MS, 3000 * MS, 60000 * MS);
  assert.deepEqual(horodatages(liste), [2000, 3000, 4000]);
  assert.equal(liste[0].keyFrame, true);
});

test('une fenetre sans keyframe recule jusqu au keyframe precedent', () => {
  const ring = remplir([[0, true], [1000, false], [2000, true], [3000, false], [4000, false]]);
  const liste = ring.select(5000 * MS, 1500 * MS, 60000 * MS);
  assert.deepEqual(horodatages(liste), [2000, 3000, 4000]);
});

test('sans keyframe avant la fenetre, le premier keyframe de l anneau est retenu', () => {
  const ring = remplir([[500, false], [1000, false], [3000, true], [4000, false]]);
  const liste = ring.select(5000 * MS, 4000 * MS, 60000 * MS);
  assert.deepEqual(horodatages(liste), [3000, 4000]);
});

test('sans aucun keyframe, aucune fenetre decodable', () => {
  const ring = remplir([[0, false], [1000, false], [2000, false]]);
  assert.equal(ring.size(), 3);
  assert.deepEqual(ring.select(2000 * MS, 1000 * MS, 60000 * MS), []);
});

test('une duree plus longue que l anneau garde tout depuis le premier keyframe', () => {
  const ring = remplir([[0, true], [1000, false], [2000, true], [2500, false]]);
  const liste = ring.select(2500 * MS, 8000 * MS, 60000 * MS);
  assert.deepEqual(horodatages(liste), [0, 1000, 2000, 2500]);
});

test('les chunks non keyframe en tete de fenetre sont ecartes', () => {
  const ring = remplir([[0, false], [1000, true], [2000, false]]);
  const liste = ring.select(2000 * MS, 2000 * MS, 60000 * MS);
  assert.deepEqual(horodatages(liste), [1000, 2000]);
  assert.equal(liste[0].keyFrame, true);
});

test('select purge les chunks plus vieux que keepUs', () => {
  const ring = remplir([
    [0, true], [1000, false], [2000, true], [3000, false], [4000, false],
    [5000, false], [6000, true], [7000, false], [8000, true], [9000, false],
  ]);
  const liste = ring.select(10000 * MS, 1000 * MS, 5000 * MS);
  assert.equal(ring.size(), 5, 'chunks anterieurs a nowUs - keepUs purges');
  assert.deepEqual(horodatages(liste), [8000, 9000]);
});

test('un chunk a exactement nowUs - keepUs est conserve', () => {
  const ring = remplir([[5000, true], [6000, false]]);
  const liste = ring.select(10000 * MS, 1000 * MS, 5000 * MS);
  assert.equal(ring.size(), 2);
  assert.deepEqual(horodatages(liste), [5000, 6000]);
});

test('un keepUs invalide ne purge rien', () => {
  const ring = remplir([[0, true], [1000, false]]);
  const liste = ring.select(60000 * MS, 1000 * MS, NaN);
  assert.equal(ring.size(), 2);
  assert.equal(liste.length, 2);
});

test('les push desordonnes sont remis en ordre a la selection', () => {
  const ring = createRing();
  ring.push(chunk(4000 * MS, true));
  ring.push(chunk(2000 * MS, true));
  ring.push(chunk(1000 * MS, false));
  ring.push(chunk(3000 * MS, false));
  const liste = ring.select(5000 * MS, 2000 * MS, 60000 * MS);
  assert.deepEqual(horodatages(liste), [2000, 3000, 4000]);
});

test('les donnees encodees sont conservees telles quelles', () => {
  const ring = createRing();
  const donnees = new Uint8Array([9, 8, 7]);
  ring.push({ timestampUs: 0, keyFrame: true, data: donnees });
  const liste = ring.select(1000 * MS, 1000 * MS, 60000 * MS);
  assert.equal(liste.length, 1);
  assert.equal(liste[0].data, donnees);
});

test('la liste renvoyee est une copie detachee de l anneau', () => {
  const ring = remplir([[0, true], [1000, false]]);
  const liste = ring.select(2000 * MS, 2000 * MS, 60000 * MS);
  liste.length = 0;
  assert.equal(ring.size(), 2);
});

test('des arguments invalides ne levent pas', () => {
  const ring = remplir([[0, true], [1000, false]]);
  for (const args of [[], [NaN], [undefined, NaN, 'x'], [-5, -5, -5]]) {
    const liste = ring.select(...args);
    assert.ok(Array.isArray(liste), JSON.stringify(args));
    assert.ok(liste.length > 0, JSON.stringify(args));
  }
});
