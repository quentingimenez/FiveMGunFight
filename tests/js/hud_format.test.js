'use strict';
// HUD de gf_ui : carte des trèfles gagnés.
// Lancer depuis la racine : node --test tests/js/hud_format.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const HUDFMT_JS = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_ui', 'html', 'hudfmt.js');
const { clovers, formatClovers } = require(HUDFMT_JS);

test('formats clover amounts with a sign and grouped thousands', () => {
  assert.equal(formatClovers(25), '+25');
  assert.equal(formatClovers(1250), '+1 250');
  assert.equal(formatClovers(1000000), '+1 000 000');
});

test('reads a clover notification', () => {
  assert.deepEqual(clovers({ clovers: 25, text: 'Élimination', mult: 1.5 }),
    { amount: 25, reason: 'Élimination', mult: '1,5' });
  assert.deepEqual(clovers({ clovers: 40, text: 'Victoire' }), { amount: 40, reason: 'Victoire', mult: null });
  assert.deepEqual(clovers({ clovers: 40, text: 'Victoire', mult: 1 }), { amount: 40, reason: 'Victoire', mult: null });
});

test('ignores anything that is not a valid clover amount', () => {
  for (const bad of [undefined, null, 0, -5, 2.5, NaN, Infinity, '25', 1000001]) {
    assert.equal(clovers({ clovers: bad, text: 'x' }), null, String(bad));
  }
  assert.equal(clovers(null), null);
  assert.equal(clovers('25'), null);
});

test('prefers the short reason over the fallback text', () => {
  assert.equal(clovers({ clovers: 25, text: '+25 trèfles · Élimination', reason: 'Élimination' }).reason, 'Élimination');
  assert.equal(clovers({ clovers: 25, text: 'Élimination', reason: 7 }).reason, 'Élimination');
});

test('keeps the reason as plain text, capped', () => {
  assert.equal(clovers({ clovers: 1 }).reason, '');
  assert.equal(clovers({ clovers: 1, text: 42 }).reason, '');
  assert.equal(clovers({ clovers: 1, text: 'a'.repeat(200) }).reason.length, 80);
});
