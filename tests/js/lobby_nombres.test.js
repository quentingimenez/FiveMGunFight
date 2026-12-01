'use strict';
// Compteurs de l'éditeur de personnage : boucle aux bornes et saisie directe.
// Lancer depuis la racine : node --test tests/js/lobby_nombres.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const nombres = require(path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_lobby', 'html', 'js', 'nombres.js'));

test('boucle : de la fin au début et du début à la fin', () => {
  assert.equal(nombres.boucler(0, -1, 0, 40), 40);
  assert.equal(nombres.boucler(40, 1, 0, 40), 0);
  assert.equal(nombres.boucler(5, 1, 0, 40), 6);
  assert.equal(nombres.boucler(5, -1, 0, 40), 4);
  assert.equal(nombres.boucler(-1, -1, -1, 12), 12, 'minimum négatif (accessoire « Aucun »)');
  assert.equal(nombres.boucler(3, 1, 3, 3), 3, 'une seule valeur possible');
});

test('saisie : nombre entier ramené dans les bornes', () => {
  assert.equal(nombres.lireSaisie('12', 0, 40), 12);
  assert.equal(nombres.lireSaisie(' 7 ', 0, 40), 7);
  assert.equal(nombres.lireSaisie('99', 0, 40), 40);
  assert.equal(nombres.lireSaisie('-5', 0, 40), 0);
  assert.equal(nombres.lireSaisie('3.7', 0, 40), 3);
  assert.equal(nombres.lireSaisie('-1', -1, 12), -1);
});

test('saisie : texte vide ou non numérique ignoré', () => {
  assert.equal(nombres.lireSaisie('', 0, 40), null);
  assert.equal(nombres.lireSaisie('abc', 0, 40), null);
  assert.equal(nombres.lireSaisie(null, 0, 40), null);
});
