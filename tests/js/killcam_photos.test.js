'use strict';
// gf_killcam : photos d armes de la video et incrustation.
// Lancer depuis la racine : node --test tests/js/killcam_photos.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const HTML = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]', 'gf_killcam', 'html');
const Photos = require(path.join(HTML, 'photos.js'));
const Incrustation = require(path.join(HTML, 'incrustation.js'));
const URL_A = 'https://cfx-nui-gf_thumbs/thumbs/weapons/A.png';
const vider = () => new Promise(r => setImmediate(() => setImmediate(r)));

function creer(options) {
  const env = { demandes: [], fermees: [], changements: 0, erreurs: [] };
  function verifier(objet) {
    if (objet !== undefined && objet !== globalThis) throw new TypeError('Illegal invocation');
  }
  env.fetch = function (url) {
    verifier(this);
    return new Promise((ok, ko) => env.demandes.push({ url, ok: () => ok({ ok: true, blob: () => Promise.resolve(url) }), http: () => ok({ ok: false }), ko }));
  };
  env.bitmap = function (blob) {
    verifier(this);
    return Promise.resolve({ width: 4, height: 2, blob, close() { env.fermees.push(blob); } });
  };
  env.photos = Photos.creer(Object.assign({ fetch: env.fetch, createImageBitmap: env.bitmap, onChange: () => { env.changements += 1; } }, options));
  return env;
}

test('photo chargee par fetch, puis rendue, avec un seul signal', async () => {
  const env = creer();
  env.photos.charger({ A: URL_A });
  await vider();
  assert.equal(env.photos.obtenir('A'), null, 'pas encore prete');
  env.demandes[0].ok();
  await vider();
  assert.equal(env.photos.obtenir('A').blob, URL_A);
  assert.equal(env.changements, 1);
  env.photos.charger({ A: URL_A });
  await vider();
  assert.equal(env.demandes.length, 1, 'meme url : pas de nouveau telechargement');
});

test('adresses et noms refuses', async () => {
  const env = creer();
  env.photos.charger({ A: 'https://exemple.test/a.png', B: 'data:text/html;base64,AA', C: false, D: 5, 'a b': URL_A, E: 'data:image/png;base64,' + 'A'.repeat(400000), F: 'https://cfx-nui-gf_thumbs.exemple.test/x.png' });
  for (const v of [null, undefined, 3, 'x']) env.photos.charger(v);
  await vider();
  assert.deepEqual(env.demandes, []);
  env.photos.charger({ G: 'data:image/png;base64,AAAA' });
  await vider();
  assert.equal(env.demandes.length, 1);
});

test('echec reseau ou 404 : silhouette, aucun rejet non gere', async () => {
  const rejets = [];
  const ecoute = e => rejets.push(e);
  process.on('unhandledRejection', ecoute);
  const env = creer();
  env.photos.charger({ A: URL_A, B: URL_A + '2' });
  await vider();
  env.demandes[0].ko(new TypeError('CORS'));
  env.demandes[1].http();
  await vider();
  assert.equal(env.photos.obtenir('A'), null);
  assert.equal(env.photos.obtenir('B'), null);
  assert.equal(env.changements, 0);
  await vider();
  process.removeListener('unhandledRejection', ecoute);
  assert.deepEqual(rejets, []);
});

test('url changee : l ancienne est fermee, sa reponse tardive ignoree', async () => {
  const env = creer();
  env.photos.charger({ A: URL_A });
  await vider();
  env.photos.charger({ A: URL_A + '?2' });
  await vider();
  env.demandes[1].ok();
  await vider();
  env.demandes[0].ok();
  await vider();
  assert.equal(env.photos.obtenir('A').blob, URL_A + '?2');
  assert.deepEqual(env.fermees, [URL_A]);
  env.photos.charger({ A: URL_A + '?3' });
  assert.deepEqual(env.fermees, [URL_A, URL_A + '?2']);
});

test('32 photos au plus, la plus vieille tombe', async () => {
  const env = creer();
  const table = {};
  for (let i = 0; i < 33; i += 1) table['N' + i] = URL_A + i;
  env.photos.charger(table);
  await vider();
  env.demandes.forEach(d => d.ok());
  await vider();
  assert.equal(env.photos.obtenir('N0'), null);
  assert.ok(env.photos.obtenir('N1') && env.photos.obtenir('N32'));
  assert.deepEqual(env.fermees, [URL_A + 0]);
});

test('sans fetch ni createImageBitmap : rien ne se passe', () => {
  for (const o of [{ fetch: undefined }, { createImageBitmap: undefined }]) {
    const env = creer(o);
    env.photos.charger({ A: URL_A });
    assert.equal(env.photos.obtenir('A'), null);
  }
});

/* --- Incrustation --------------------------------------------------------- */

function incruster(Faux) {
  const env = { appliques: [], charges: [], dessins: [], photos: [], erreurs: [], onChange: null };
  env.inc = Incrustation.creer({
    HudEtat: { creer: () => ({ appliquer: m => env.appliques.push(m), charger: e => env.charges.push(e), vue: () => ({}), version: () => 1 }) },
    HudDessin: { dessiner: (...a) => env.dessins.push(a) },
    Photos: Faux === null ? undefined : Faux || { creer: o => { env.onChange = o.onChange; return { charger: t => env.photos.push(t), obtenir: n => 'photo ' + n }; } },
    maintenantMs: () => 0, onError: e => env.erreurs.push(e)
  });
  env.c = { largeur: 10, hauteur: 5, canvasHud: {}, ctxHud: { clearRect() {} }, ctx2d: { images: 0, drawImage() { this.images += 1; } } };
  return env;
}

test('weapon_photos va aux photos, jamais a l etat du HUD', () => {
  const env = incruster();
  env.inc.hud({ type: 'weapon_photos', data: { A: URL_A } });
  env.inc.hud({ type: 'vitals' });
  assert.deepEqual(env.photos, [{ A: URL_A }]);
  assert.deepEqual(env.appliques, [{ type: 'vitals' }]);
  env.inc.hudEtat({ photos: { B: URL_A } });
  assert.deepEqual(env.photos[1], { B: URL_A });
  assert.equal(env.charges.length, 1);
});

test('le calque est redessine une fois quand une photo ou une police arrive', () => {
  const env = incruster();
  for (let i = 0; i < 3; i += 1) env.inc.composer(env.c, 0, 0, i);
  assert.equal(env.dessins.length, 1);
  assert.equal(env.dessins[0][4]('A'), 'photo A');
  env.onChange();
  env.inc.composer(env.c, 0, 0, 3);
  env.inc.composer(env.c, 0, 0, 4);
  assert.equal(env.dessins.length, 2);
  env.inc.redessiner();
  env.inc.composer(env.c, 0, 0, 5);
  assert.equal(env.dessins.length, 3);
});

test('photos absentes ou en erreur : l image est quand meme composee', () => {
  const sans = incruster(null);
  sans.inc.hud({ type: 'weapon_photos', data: {} });
  sans.inc.composer(sans.c, 0, 0, 0);
  assert.equal(sans.dessins[0][4], null);
  const casse = incruster({ creer: () => ({ charger: () => { throw new Error('x'); }, obtenir: () => null }) });
  casse.inc.hud({ type: 'weapon_photos', data: {} });
  casse.inc.composer(casse.c, 0, 0, 0);
  assert.equal(casse.c.ctx2d.images, 1);
  assert.equal(casse.erreurs.length, 1);
});
