'use strict';
// gf_killcam NUI : cadence d'images sans derive.
// Lancer depuis la racine : node --test tests/js/killcam_cadence.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const HTML = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_killcam', 'html');
const Cadence = require(path.join(HTML, 'cadence.js'));

function simuler(appelsParSeconde, dureeS) {
  const compteur = Cadence.creer(30, 0);
  let prises = 0;
  const appels = Math.round(appelsParSeconde * dureeS);
  for (let i = 0; i < appels; i += 1) {
    if (compteur.prendre(i * (1000 / appelsParSeconde))) prises += 1;
  }
  return { prises, perdues: compteur.perdues };
}

test('144 appels par seconde pendant 60 s : 1800 prises, aucune perdue', () => {
  const resultat = simuler(144, 60);
  assert.ok(Math.abs(resultat.prises - 1800) <= 1, 'prises = ' + resultat.prises);
  assert.equal(resultat.perdues, 0);
});

test('60 appels par seconde pendant 60 s : 1800 prises, aucune perdue', () => {
  const resultat = simuler(60, 60);
  assert.ok(Math.abs(resultat.prises - 1800) <= 1, 'prises = ' + resultat.prises);
  assert.equal(resultat.perdues, 0);
});

test('20 appels par seconde pendant 60 s : environ 1200 prises et 600 perdues', () => {
  const resultat = simuler(20, 60);
  assert.ok(Math.abs(resultat.prises - 1200) <= 2, 'prises = ' + resultat.prises);
  assert.ok(Math.abs(resultat.perdues - 600) <= 2, 'perdues = ' + resultat.perdues);
});

test('une pause de 500 ms coute environ 15 echeances', () => {
  const compteur = Cadence.creer(30, 0);
  const periode = 1000 / 30;
  for (let i = 0; i <= 30; i += 1) {
    compteur.prendre(i * periode);
  }
  const avant = compteur.perdues;
  const prise = compteur.prendre(1000 + 500);
  const apres = compteur.perdues;
  assert.equal(prise, true);
  assert.ok(apres - avant >= 1, 'au moins une echeance perdue');
  assert.ok(apres - avant >= 12 && apres - avant <= 16, 'perdues ~15, obtenu ' + (apres - avant));
});

test('creer refuse une cadence invalide', () => {
  for (const fps of [0, -1, -30, NaN, Infinity, -Infinity, 'abc', null, undefined]) {
    assert.throws(() => Cadence.creer(fps, 0), String(fps));
  }
  assert.doesNotThrow(() => Cadence.creer(30, 0));
  assert.doesNotThrow(() => Cadence.creer(1, 0));
});
