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

// ------------------------------------------------------------------ window.LobbyMusique
// Les Paramètres du lobby règlent la même musique que la barre du logo, par
// window.LobbyMusique : etat(), regler(volume), reglerCran(cran), basculer(), abonner(fn).
const { creerDocument, creerLobby } = require('./lib/faux_dom.js');
const { demarrer } = require(MUSIQUE_JS);

function fenetre(stocke) {
  const stock = { gf_lobby_volume: stocke };
  const sons = [];
  function Audio(source) {
    this.source = source;
    this.volume = 1;
    this.paused = true;
    this.ecouteurs = {};
    this.addEventListener = (type, fn) => { this.ecouteurs[type] = fn; };
    this.play = () => { this.paused = false; return { catch() {} }; };
    this.pause = () => { this.paused = true; };
    sons.push(this);
  }
  const win = {
    Lobby: creerLobby(),
    document: creerDocument(null),
    Audio,
    localStorage: {
      getItem: (cle) => (cle in stock && stock[cle] !== undefined ? stock[cle] : null),
      setItem: (cle, valeur) => { stock[cle] = valeur; },
    },
  };
  demarrer(win);
  return { win, stock, son: sons[0] };
}

test('LobbyMusique gives the stored volume and says when a track is there', () => {
  const { win, son } = fenetre('0.5');
  assert.equal(typeof win.LobbyMusique, 'object');
  assert.deepEqual(win.LobbyMusique.etat(), { volume: 0.5, cran: 73, muet: false, disponible: false });
  son.ecouteurs.canplay();
  assert.equal(win.LobbyMusique.etat().disponible, true);
  son.ecouteurs.error();
  assert.equal(win.LobbyMusique.etat().disponible, false);
});

test('LobbyMusique.regler sets, stores and announces the volume', () => {
  const { win, stock, son } = fenetre('0.5');
  let annonces = 0;
  win.LobbyMusique.abonner(() => { annonces += 1; });
  win.LobbyMusique.regler(0.35);
  assert.equal(win.LobbyMusique.etat().volume, 0.35);
  assert.equal(stock.gf_lobby_volume, '0.35');
  assert.equal(son.volume, 0.35);
  assert.equal(annonces, 1);

  win.LobbyMusique.regler(7);
  assert.equal(win.LobbyMusique.etat().volume, 1, 'bounded to 1');
  win.LobbyMusique.regler('x');
  assert.equal(win.LobbyMusique.etat().volume, 1, 'garbage ignored');
  assert.equal(annonces, 2);
});

// Le panneau Paramètres parle en crans du curseur (0 à 100), comme la barre du
// logo : la course est progressive (volumeCurseur), pas linéaire.
test('LobbyMusique.reglerCran follows the slider curve of the logo bar', () => {
  const { win, stock } = fenetre('0.5');
  let annonces = 0;
  win.LobbyMusique.abonner(() => { annonces += 1; });
  win.LobbyMusique.reglerCran(50);
  assert.equal(win.LobbyMusique.etat().cran, 50);
  assert.equal(win.LobbyMusique.etat().volume, volumeCurseur('50'));
  assert.equal(stock.gf_lobby_volume, String(volumeCurseur('50')));
  assert.equal(annonces, 1);
  win.LobbyMusique.reglerCran('20');
  assert.equal(win.LobbyMusique.etat().cran, 20, 'slider text accepted');
  win.LobbyMusique.reglerCran(150);
  assert.deepEqual([win.LobbyMusique.etat().cran, win.LobbyMusique.etat().volume], [100, 1], 'bounded to 100');
  win.LobbyMusique.reglerCran('x');
  win.LobbyMusique.reglerCran(undefined);
  assert.equal(win.LobbyMusique.etat().cran, 100, 'garbage ignored');
  assert.equal(annonces, 3);
});

test('LobbyMusique.basculer mutes and unmutes without losing the volume', () => {
  const { win, stock, son } = fenetre('0.5');
  let annonces = 0;
  win.LobbyMusique.abonner(() => { annonces += 1; });
  win.LobbyMusique.basculer();
  assert.deepEqual(win.LobbyMusique.etat(), { volume: 0.5, cran: 73, muet: true, disponible: false });
  assert.equal(son.volume, 0);
  win.LobbyMusique.basculer();
  assert.equal(win.LobbyMusique.etat().muet, false);
  assert.equal(son.volume, 0.5);
  assert.equal(stock.gf_lobby_volume, '0.5', 'mute is not stored');
  assert.equal(annonces, 2);
});

test('setting a volume while muted brings the sound back', () => {
  const { win } = fenetre('0.5');
  win.LobbyMusique.basculer();
  win.LobbyMusique.regler(0.2);
  assert.deepEqual(win.LobbyMusique.etat(), { volume: 0.2, cran: 48, muet: false, disponible: false });
});
