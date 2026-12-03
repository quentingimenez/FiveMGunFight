'use strict';
// Curseurs de volume (écran de chargement et lobby) : la course est
// une loi de puissance (volume audio = position puissance 2,2), identique sur
// les deux pages, et le volume déjà stocké chez un joueur garde le même son.
// Lancer depuis la racine : node --test tests/js/volume_progressif.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const RESSOURCES = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]');
const CHARGEMENT = path.join(RESSOURCES, 'gf_loadscreen', 'html');
const chargement = require(path.join(CHARGEMENT, 'js', 'chargement.js'));
const musique = require(path.join(RESSOURCES, 'gf_lobby', 'html', 'js', 'musique.js'));

const PAGES = { gf_loadscreen: chargement, gf_lobby: musique };

function proche(recu, attendu, message) {
  assert.ok(Math.abs(recu - attendu) < 1e-6, `${message || ''} : ${recu} au lieu de ${attendu}`);
}

/* Élément factice : styles, attributs et écouteurs suffisent aux deux pages. */
function element() {
  const classes = new Set();
  const ecouteurs = {};
  return {
    value: '', textContent: '', className: '', paused: true, enfants: [], styles: {}, attributs: {},
    classes,
    classList: {
      add: (c) => classes.add(c),
      remove: (c) => classes.delete(c),
      toggle(c, actif) { if (actif) classes.add(c); else classes.delete(c); },
    },
    style: { setProperty(nom, v) { this[nom] = v; } },
    setAttribute(nom, v) { this.attributs[nom] = String(v); },
    addEventListener(type, fn) { (ecouteurs[type] = ecouteurs[type] || []).push(fn); },
    emettre(type, ev) { (ecouteurs[type] || []).forEach((fn) => fn(ev || {})); },
    appendChild(e) { this.enfants.push(e); return e; },
    removeChild(e) { this.enfants = this.enfants.filter((x) => x !== e); return e; },
    blur() {},
    play() { this.paused = false; },
    pause() { this.paused = true; },
    getContext: () => ({ clearRect() {}, beginPath() {}, arc() {}, fill() {} }),
  };
}

function stockage(depart) {
  const donnees = Object.assign({}, depart);
  return {
    donnees,
    getItem: (cle) => (cle in donnees ? donnees[cle] : null),
    setItem(cle, v) { donnees[cle] = String(v); },
  };
}

/* Vraie page de chargement : chargement.js puis app.js, sans navigateur. */
function pageChargement(depart) {
  const parId = {};
  const doc = {
    body: element(),
    getElementById: (id) => (parId[id] = parId[id] || element()),
  };
  const magasin = stockage(depart);
  const ctx = {
    document: doc, localStorage: magasin, performance: { now: () => 0 },
    requestAnimationFrame() {}, addEventListener() {}, innerWidth: 100, innerHeight: 100,
  };
  ctx.window = ctx;
  vm.createContext(ctx);
  for (const f of ['chargement.js', 'app.js']) {
    vm.runInContext(fs.readFileSync(path.join(CHARGEMENT, 'js', f), 'utf8'), ctx);
  }
  return {
    cle: 'gf_loadscreen_volume', magasin, audio: parId.musique, curseur: parId.volume,
    niveau: () => parId.volume.style['--v'], texte: () => parId['volume-val'].textContent,
  };
}

/* Vraie musique du lobby, avec un faux lobby et un faux lecteur. */
function pageLobby(depart) {
  const marque = element();
  const audio = element();
  const abonnes = {};
  const magasin = stockage(depart);
  musique.demarrer({
    Lobby: { on(nom, fn) { abonnes[nom] = fn; } },
    Audio: function Audio() { return audio; },
    localStorage: magasin,
    document: {
      readyState: 'complete', querySelector: () => marque, addEventListener() {},
      createElement: element, createElementNS: element,
    },
  });
  abonnes.state({ me: { inLobby: true } });
  const [bouton, curseur] = marque.enfants[0].enfants;
  return {
    cle: 'gf_lobby_volume', magasin, audio, bouton, curseur,
    niveau: () => curseur.style['--niveau'],
  };
}

const OUVRIR = { gf_loadscreen: pageChargement, gf_lobby: pageLobby };

function glisser(page, position) {
  page.curseur.value = String(position);
  page.curseur.emettre('input');
}

for (const [nom, api] of Object.entries(PAGES)) {
  test(`${nom} : le volume suit la loi de puissance 2,2`, () => {
    proche(api.volumeCurseur('0'), 0);
    proche(api.volumeCurseur('10'), 0.0063096);
    proche(api.volumeCurseur('50'), 0.2176376);
    proche(api.volumeCurseur('80'), 0.6120656);
    proche(api.volumeCurseur('100'), 1);
  });

  test(`${nom} : position hors bornes ou illisible`, () => {
    proche(api.volumeCurseur('150'), 1);
    proche(api.volumeCurseur('-3'), 0);
    proche(api.volumeCurseur('x'), 0);
    proche(api.volumeCurseur('Infinity'), 0);
  });

  test(`${nom} : chaque cran du curseur retombe sur lui-même`, () => {
    for (let p = 0; p <= 100; p++) assert.equal(api.curseurVolume(api.volumeCurseur(String(p))), p);
  });

  test(`${nom} : chaque cran monte le volume, de plus en plus`, () => {
    let pas = 0;
    for (let p = 1; p <= 100; p++) {
      const suivant = api.volumeCurseur(String(p)) - api.volumeCurseur(String(p - 1));
      assert.ok(suivant > pas, `cran ${p}`);
      pas = suivant;
    }
  });

  test(`${nom} : glisser à 50 donne 22 % du volume, curseur à 50`, () => {
    const page = OUVRIR[nom]();
    glisser(page, 50);
    proche(page.audio.volume, 0.2176376, 'audio');
    assert.equal(Number(page.curseur.value), 50);
    assert.equal(page.niveau(), '50%');
    proche(Number(page.magasin.donnees[page.cle]), 0.2176376, 'stocké');
  });

  test(`${nom} : un volume déjà stocké garde le même son`, () => {
    const page = OUVRIR[nom]({ gf_loadscreen_volume: '0.64', gf_lobby_volume: '0.64' });
    proche(page.audio.volume, 0.64, 'audio');
    assert.equal(Number(page.curseur.value), 82);
    assert.equal(page.niveau(), '82%');
  });
}

test('les deux pages ont exactement la même course', () => {
  for (let p = 0; p <= 100; p++) {
    assert.equal(chargement.volumeCurseur(String(p)), musique.volumeCurseur(String(p)), `cran ${p}`);
    assert.equal(chargement.curseurVolume(p / 100), musique.curseurVolume(p / 100), `volume ${p / 100}`);
  }
});

test('volumes de départ : même son qu’avant, 30 % (curseur 58) et 20 % (curseur 48)', () => {
  const avant = pageChargement();
  proche(avant.audio.volume, 0.3);
  assert.equal(Number(avant.curseur.value), 58);
  assert.equal(Number(avant.texte()), 58);
  const lobby = pageLobby();
  proche(lobby.audio.volume, 0.2);
  assert.equal(Number(lobby.curseur.value), 48);
});

test('page de chargement : la valeur écrite dans le HTML est celle du départ', () => {
  const html = fs.readFileSync(path.join(CHARGEMENT, 'index.html'), 'utf8');
  const position = chargement.curseurVolume(chargement.VOLUME_DEFAUT);
  assert.match(html, new RegExp(`id="volume"[^>]* value="${position}"`));
  assert.match(html, new RegExp(`<span id="volume-val">${position}</span>`));
});

test('lobby : couper met le son et la barre à zéro, remettre rend le volume', () => {
  const page = pageLobby();
  glisser(page, 50);
  page.bouton.emettre('click');
  assert.equal(page.audio.volume, 0);
  assert.equal(page.niveau(), '0%');
  assert.equal(Number(page.curseur.value), 50);
  page.bouton.emettre('click');
  proche(page.audio.volume, 0.2176376);
  assert.equal(page.niveau(), '50%');
});
