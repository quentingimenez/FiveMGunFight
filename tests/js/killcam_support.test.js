'use strict';
// gf_killcam NUI : aides pures de la page de capture, sans DOM.
// Lancer depuis la racine : node --test tests/js/killcam_support.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const HTML = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_killcam', 'html');
const support = require(path.join(HTML, 'support.js'));

test('sans objet de config, les valeurs par defaut sont 854x480 a 24 i/s', () => {
  const cfg = support.normaliserConfig(null);
  assert.equal(cfg.width, 854);
  assert.equal(cfg.height, 480);
  assert.equal(cfg.fps, 24);
  assert.equal(cfg.bitrate, 1500000);
  assert.equal(cfg.ringMs, 30000);
  assert.equal(cfg.segmentMs, 4000);
  assert.equal(cfg.maxClipChars, 0);
});

test('les valeurs hors bornes retombent sur le defaut ou le maximum', () => {
  assert.equal(support.normaliserConfig({ fps: 0 }).fps, 24);
  assert.equal(support.normaliserConfig({ fps: 120 }).fps, 60);
  assert.equal(support.normaliserConfig({ width: 99999 }).width, 1920);
  assert.equal(support.normaliserConfig({ height: '480' }).height, 480);
});

test('une valeur non numerique ne fait pas lever', () => {
  const cfg = support.normaliserConfig({ width: 'abc', bitrate: NaN });
  assert.equal(cfg.width, 854);
  assert.equal(cfg.bitrate, 1500000);
});

test('entier arrondit et borne', () => {
  assert.equal(support.entier(23.6, 1, 60, 24), 24);
  assert.equal(support.entier(-5, 1, 60, 24), 24);
  assert.equal(support.entier(1000, 1, 60, 24), 60);
});

test('raisonDe extrait un message exploitable', () => {
  assert.equal(support.raisonDe(null), 'erreur inconnue');
  assert.equal(support.raisonDe('simple'), 'simple');
  assert.equal(support.raisonDe(new Error('boum')), 'boum');
});

test('bytesToBase64 encode des octets, y compris au-dela d une tranche', () => {
  const octets = new Uint8Array(70000);
  for (let i = 0; i < octets.length; i += 1) octets[i] = i % 251;
  const attendu = Buffer.from(octets).toString('base64');
  assert.equal(support.bytesToBase64(octets), attendu);
});

test('les shaders retournent la texture en Y', () => {
  assert.match(support.VERTEX_SHADER, /vUv = vec2\(uv\.x, 1\.0 - uv\.y\)/);
  assert.match(support.FRAGMENT_SHADER, /texture2D\(tDiffuse, vUv\)/);
});
