'use strict';
// Écran de chargement : progression affichée, libellés, volume de la musique.
// Lancer depuis la racine : node --test tests/js/loadscreen_chargement.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const JS = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_loadscreen', 'html', 'js', 'chargement.js');
const ch = require(JS);

test('état initial : 0 %, rien de chargé', () => {
  const e = ch.etatInitial();
  assert.equal(ch.cible(e), 0);
  assert.equal(ch.termine(e), false);
});

test('loadProgress fait avancer la cible, sans jamais reculer', () => {
  let e = ch.etatInitial();
  e = ch.recevoir(e, { eventName: 'loadProgress', loadFraction: 0.5 });
  const a = ch.cible(e);
  assert.ok(a > 0 && a < 100, `cible ${a}`);
  e = ch.recevoir(e, { eventName: 'loadProgress', loadFraction: 0.2 });
  assert.equal(ch.cible(e), a, 'la barre ne recule pas');
});

test('les étapes d’initialisation comptent aussi', () => {
  let e = ch.etatInitial();
  e = ch.recevoir(e, { eventName: 'startInitFunctionOrder', type: 'INIT_BEFORE_MAP_LOADED', count: 10 });
  e = ch.recevoir(e, { eventName: 'initFunctionInvoking', type: 'INIT_BEFORE_MAP_LOADED', idx: 5 });
  assert.ok(ch.cible(e) > 0);
});

test('jeu chargé : 100 % et libellé de connexion', () => {
  let e = ch.etatInitial();
  e = ch.recevoir(e, { eventName: 'loadProgress', loadFraction: 1 });
  assert.equal(ch.cible(e), 100);
  assert.equal(ch.termine(e), true);
  assert.match(ch.libelle(e), /connexion/i);
});

test('avant 100 %, la cible reste sous 100', () => {
  let e = ch.etatInitial();
  e = ch.recevoir(e, { eventName: 'loadProgress', loadFraction: 0.999 });
  assert.ok(ch.cible(e) < 100);
  assert.equal(ch.termine(e), false);
});

test('messages inconnus ou malformés : état inchangé', () => {
  const e = ch.etatInitial();
  assert.deepEqual(ch.recevoir(e, null), e);
  assert.deepEqual(ch.recevoir(e, { eventName: 'loadProgress', loadFraction: 'x' }), e);
  assert.deepEqual(ch.recevoir(e, { eventName: 'autre' }), e);
});

test('affichage lissé : avance vers la cible sans la dépasser', () => {
  let v = 0;
  for (let i = 0; i < 5; i++) v = ch.lisser(v, 60, 0.016);
  assert.ok(v > 0 && v < 60);
  for (let i = 0; i < 2000; i++) v = ch.lisser(v, 60, 0.016);
  assert.ok(Math.abs(v - 60) < 0.01);
  assert.equal(ch.lisser(70, 60, 0.016), 70, 'jamais de recul');
});

test('volume de départ : 30 %', () => {
  assert.equal(ch.VOLUME_DEFAUT, 0.3);
});

test('volume borné entre 0 et 1, défaut si invalide', () => {
  assert.equal(ch.volumeBorne(2), 1);
  assert.equal(ch.volumeBorne(-1), 0);
  assert.equal(ch.volumeBorne('0.4'), 0.4);
  assert.equal(ch.volumeBorne('abc'), ch.VOLUME_DEFAUT);
  assert.equal(ch.volumeBorne(null), ch.VOLUME_DEFAUT);
});

test('touche ESPACE : bascule muet, les autres touches non', () => {
  assert.equal(ch.estToucheMuet({ code: 'Space' }), true);
  assert.equal(ch.estToucheMuet({ key: ' ' }), true);
  assert.equal(ch.estToucheMuet({ code: 'KeyA', key: 'a' }), false);
  assert.equal(ch.estToucheMuet({ code: 'Space', repeat: true }), false);
});
