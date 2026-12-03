'use strict';
// Places d'un mode sur les cartes du lobby : « 100/100 joueurs », carte pleine.
// Lancer depuis la racine : node --test tests/js/lobby_places.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const places = require(path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_lobby', 'html', 'js', 'places.js'));

test('libellé : sans plafond, le nombre de joueurs seul', () => {
  assert.equal(places.libelle({ players: 0 }), '0 joueurs');
  assert.equal(places.libelle({ players: 1 }), '1 joueur');
  assert.equal(places.libelle({ players: 12 }), '12 joueurs');
});

test('libellé : avec plafond, les places', () => {
  assert.equal(places.libelle({ players: 0, maxPlayers: 100 }), '0/100 joueurs');
  assert.equal(places.libelle({ players: 1, maxPlayers: 100 }), '1/100 joueurs');
  assert.equal(places.libelle({ players: 100, maxPlayers: 100 }), '100/100 joueurs');
});

test('pleine : seulement quand le plafond est atteint', () => {
  assert.equal(places.pleine({ players: 99, maxPlayers: 100 }), false);
  assert.equal(places.pleine({ players: 100, maxPlayers: 100 }), true);
  assert.equal(places.pleine({ players: 120, maxPlayers: 100 }), true);
  assert.equal(places.pleine({ players: 500 }), false, 'mode sans plafond');
  assert.equal(places.pleine({ players: 0, maxPlayers: 0 }), false, 'plafond nul = pas de plafond');
});

test('état incomplet : rien ne casse', () => {
  assert.equal(places.libelle(null), '0 joueurs');
  assert.equal(places.libelle({}), '0 joueurs');
  assert.equal(places.libelle({ players: 'x', maxPlayers: 'y' }), '0 joueurs');
  assert.equal(places.pleine(null), false);
  assert.equal(places.pleine({}), false);
});
