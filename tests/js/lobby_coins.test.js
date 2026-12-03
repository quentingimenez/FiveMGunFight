'use strict';
// Pastille COINS du lobby (gf_lobby/html/js/coin.js). Elle se monte à droite de la
// pastille des trèfles quand celle-ci existe. Sans elle, le filet annoncé par le
// script (15 s, soit 60 essais de 250 ms) monte la pastille en tête du groupe.
// Lancer depuis la racine : node --test tests/js/lobby_coins.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const { Noeud, chercher, creerDocument, creerLobby, charger } = require('./lib/faux_dom.js');

const COIN_JS = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_lobby', 'html', 'js', 'coin.js');

// Groupe d'icônes du haut (avec une icône « amis ») ; minuteurs simulés, un tic = un essai.
function monter() {
  const lobby = creerLobby();
  const groupe = new Noeud('div', 'hub-topicons');
  groupe.appendChild(new Noeud('button', 'icon-amis'));
  const corps = new Noeud('body', '');
  corps.appendChild(groupe);
  const minuteurs = [];
  const window = {
    Lobby: lobby,
    Hub: { open() {}, register() {}, current() { return 'lobby'; } },
    setInterval(fn) {
      minuteurs.push({ fn, actif: true });
      return minuteurs.length;
    },
    clearInterval(id) {
      minuteurs[id - 1].actif = false;
    },
  };
  charger(COIN_JS, { window, document: creerDocument(corps) });
  const tic = () => {
    const minuteur = minuteurs[0];
    if (minuteur && minuteur.actif) minuteur.fn();
  };
  return { lobby, groupe, minuteurs, tic };
}

test('avec la pastille des trèfles, la pastille COINS se place juste après elle', () => {
  const { groupe, tic } = monter();
  const trefles = new Noeud('button', 'trefle-pill');
  groupe.insertBefore(trefles, groupe.firstChild);
  tic();
  const pastille = chercher(groupe, '.coin-pill')[0];
  assert.ok(pastille, 'pastille COINS absente');
  assert.equal(groupe.enfants.indexOf(pastille), groupe.enfants.indexOf(trefles) + 1);
});

test('sans pastille des trèfles : rien avant le filet de 15 s, puis la pastille en tête', () => {
  const { groupe, tic, minuteurs } = monter();
  for (let essai = 0; essai < 60; essai += 1) tic();
  assert.equal(chercher(groupe, '.coin-pill').length, 0, 'pastille montée avant le filet');
  tic();
  const pastille = chercher(groupe, '.coin-pill')[0];
  assert.ok(pastille, 'pastille COINS absente après le filet de 15 s');
  assert.equal(groupe.firstChild, pastille, 'pastille hors de la tête du groupe');
  assert.equal(minuteurs[0].actif, false, 'minuteur non arrêté après le filet');
});

test('une pastille des trèfles qui arrive plus tard reste la référence de placement', () => {
  const { groupe, tic } = monter();
  tic();
  tic();
  const trefles = new Noeud('button', 'trefle-pill');
  groupe.insertBefore(trefles, groupe.firstChild);
  tic();
  const pastille = chercher(groupe, '.coin-pill')[0];
  assert.ok(pastille, 'pastille COINS absente');
  assert.equal(groupe.enfants.indexOf(pastille), groupe.enfants.indexOf(trefles) + 1);
});

test('le solde reçu met à jour la pastille', () => {
  const { lobby, groupe, tic } = monter();
  groupe.insertBefore(new Noeud('button', 'trefle-pill'), groupe.firstChild);
  tic();
  lobby.emettre('hubBoutique', { packs: [], balance: 1234 });
  assert.equal(chercher(groupe, '.coin-balance')[0].textContent, '1 234');
});

test('un solde reçu avant le montage de la pastille est affiché dès le montage', () => {
  const { lobby, groupe, tic } = monter();
  lobby.emettre('hubBoutique', { packs: [], balance: 1234 }); // avant la pastille des trèfles
  groupe.insertBefore(new Noeud('button', 'trefle-pill'), groupe.firstChild);
  tic();
  const solde = chercher(groupe, '.coin-balance')[0];
  assert.ok(solde, 'pastille COINS absente');
  assert.equal(solde.textContent, '1 234', 'solde reçu avant le montage perdu');
});

test('une réponse sans solde (lecture en panne) ne met pas la pastille à 0', () => {
  const { lobby, groupe, tic } = monter();
  groupe.insertBefore(new Noeud('button', 'trefle-pill'), groupe.firstChild);
  tic();
  lobby.emettre('hubBoutique', { packs: [], error: 'error' });
  assert.equal(chercher(groupe, '.coin-balance')[0].textContent, '—', 'faux solde affiché');
});
