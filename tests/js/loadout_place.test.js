'use strict';
// Choix des armes (mode attaque) : chaque clic remplace un emplacement, en
// alternant 1, 2, 1, 2… sans devoir déséquiper.
// Lancer depuis la racine : node --test tests/js/loadout_place.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const LOADOUT_JS = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_ui', 'html', 'loadout.js');
const { place } = require(LOADOUT_JS);

const never = () => false;
// Familles de coloris : 10 et 11 sont deux couleurs de la même arme.
const family = { 10: 'pistol', 11: 'pistol' };
const twins = (a, b) => a !== b && family[a] !== undefined && family[a] === family[b];

test('expose place', () => {
  assert.equal(typeof place, 'function');
});

test('fills slot 1, then slot 2, then replaces slot 1 again', () => {
  let s = place([], 0, 1, 2, never);
  assert.deepEqual(s, { selected: [1], cursor: 1 });
  s = place(s.selected, s.cursor, 2, 2, never);
  assert.deepEqual(s, { selected: [1, 2], cursor: 0 });
  s = place(s.selected, s.cursor, 3, 2, never);
  assert.deepEqual(s, { selected: [3, 2], cursor: 1 });
  s = place(s.selected, s.cursor, 4, 2, never);
  assert.deepEqual(s, { selected: [3, 4], cursor: 0 });
  s = place(s.selected, s.cursor, 5, 2, never);
  assert.deepEqual(s, { selected: [5, 4], cursor: 1 });
});

test('a full loadout from the previous round is replaced from slot 1', () => {
  assert.deepEqual(place([1, 2], 0, 7, 2, never), { selected: [7, 2], cursor: 1 });
});

test('an empty slot is filled before anything is replaced', () => {
  assert.deepEqual(place([1], 0, 2, 2, never), { selected: [1, 2], cursor: 0 });
});

test('clicking a chosen weapon never removes it', () => {
  assert.deepEqual(place([1, 2], 1, 2, 2, never), { selected: [1, 2], cursor: 0 });
  assert.deepEqual(place([1], 1, 1, 2, never), { selected: [1], cursor: 1 });
});

test('a weapon already in the other slot swaps instead of being duplicated', () => {
  assert.deepEqual(place([1, 2], 0, 2, 2, never), { selected: [2, 1], cursor: 1 });
  assert.deepEqual(place([1, 2], 1, 1, 2, never), { selected: [2, 1], cursor: 0 });
});

test('another colour of a chosen weapon recolours it in place', () => {
  assert.deepEqual(place([10, 2], 1, 11, 2, twins), { selected: [11, 2], cursor: 1 });
  assert.deepEqual(place([2, 10], 1, 11, 2, twins), { selected: [2, 11], cursor: 1 });
});

test('never returns two weapons of the same family', () => {
  const s = place([10, 2], 1, 11, 2, twins);
  assert.equal(s.selected.filter(id => family[id] === 'pistol').length, 1);
});

test('works with a single slot', () => {
  assert.deepEqual(place([], 0, 1, 1, never), { selected: [1], cursor: 0 });
  assert.deepEqual(place([1], 0, 2, 1, never), { selected: [2], cursor: 0 });
});

test('recovers from an invalid cursor and does not mutate its input', () => {
  const input = [1, 2];
  assert.deepEqual(place(input, 9, 3, 2, never), { selected: [3, 2], cursor: 1 });
  assert.deepEqual(place(input, -1, 3, 2, never), { selected: [3, 2], cursor: 1 });
  assert.deepEqual(input, [1, 2]);
});
