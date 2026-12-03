'use strict';
// Musique du lobby : volume relu depuis le stockage local, borné, et
// conversion du curseur (0 à 100) en volume audio (0 à 1).
// Lancer depuis la racine : node --test tests/js/lobby_musique.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const MUSIQUE_JS = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_lobby', 'html', 'js', 'musique.js');
const { volumeLu, volumeCurseur, DEFAUT } = require(MUSIQUE_JS);

test('default volume is low (20 %)', () => {
  assert.equal(DEFAUT, 0.2);
  assert.equal(volumeLu(null), DEFAUT);
  assert.equal(volumeLu(undefined), DEFAUT);
});

test('reads a stored volume between 0 and 1', () => {
  assert.equal(volumeLu('0'), 0);
  assert.equal(volumeLu('0.5'), 0.5);
  assert.equal(volumeLu('1'), 1);
});

test('falls back to the default on garbage or out of range values', () => {
  for (const bad of ['', 'abc', '-0.1', '1.5', 'NaN', 'Infinity', '{}']) {
    assert.equal(volumeLu(bad), DEFAUT, bad);
  }
});

// Course progressive : le détail est dans volume_progressif.test.js.
test('turns the 0-100 slider into a 0-1 volume', () => {
  assert.equal(volumeCurseur('0'), 0);
  assert.equal(volumeCurseur('50').toFixed(4), '0.2176');
  assert.equal(volumeCurseur('100'), 1);
  assert.equal(volumeCurseur('150'), 1);
  assert.equal(volumeCurseur('-3'), 0);
  assert.equal(volumeCurseur('x'), 0);
});
