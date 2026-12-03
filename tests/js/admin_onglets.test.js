'use strict';
// Panneau admin : navigation clavier des onglets. Seuls les onglets visibles (sans
// classe « hidden ») entrent dans l'ordre, dans l'ordre du document ; si l'onglet
// actif devient caché après un changement de droits, on revient à « players ».
// Lancer depuis la racine : node --test tests/js/admin_onglets.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const racine = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]', 'gf_admin', 'html');
const onglets = require(path.join(racine, 'onglets.js'));

/** Faux bouton d'onglet : data-tab et classe « hidden », comme dans le DOM. */
function bouton(nom, cache) {
  return {
    getAttribute: (attribut) => (attribut === 'data-tab' ? nom : null),
    classList: { contains: (classe) => classe === 'hidden' && cache === true },
  };
}

const TOUS = [bouton('players'), bouton('matches'), bouton('tools'), bouton('sanctions', true), bouton('journal', true)];

test('ordre : seuls les onglets visibles, dans l’ordre du document', () => {
  assert.deepEqual(onglets.visibles(TOUS), ['players', 'matches', 'tools']);
  const ouverts = [bouton('players'), bouton('sanctions'), bouton('journal')];
  assert.deepEqual(onglets.visibles(ouverts), ['players', 'sanctions', 'journal']);
});

test('flèches : parcours circulaire entre onglets visibles, sans passer par un onglet caché', () => {
  const ordre = ['players', 'matches', 'tools', 'journal'];
  assert.equal(onglets.suivant(ordre, 'players', 1), 'matches');
  assert.equal(onglets.suivant(ordre, 'tools', 1), 'journal');
  assert.equal(onglets.suivant(ordre, 'journal', 1), 'players');
  assert.equal(onglets.suivant(ordre, 'players', -1), 'journal');
  assert.equal(onglets.suivant(ordre, 'matches', -1), 'players');
});

test('onglet actif caché ou inconnu : retour à « players », ou au premier visible', () => {
  assert.equal(onglets.suivant(['players', 'tools'], 'matches', 1), 'players');
  assert.equal(onglets.suivant(['tools', 'journal'], 'players', 1), 'tools');
  assert.equal(onglets.apresChangementDroits(['players', 'tools'], 'matches'), 'players');
});

test('changement de droits : l’onglet actif reste s’il est visible, sinon « players »', () => {
  assert.equal(onglets.apresChangementDroits(['players', 'journal'], 'journal'), 'journal');
  assert.equal(onglets.apresChangementDroits(['players', 'journal'], 'matches'), 'players');
  assert.equal(onglets.apresChangementDroits(['tools', 'journal'], 'matches'), 'tools');
});

test('panneau : app.js n’a plus de liste d’onglets en dur et appelle le module', () => {
  const app = fs.readFileSync(path.join(racine, 'app.js'), 'utf8');
  assert.ok(!app.includes("['players', 'matches', 'tools']"), 'plus de liste en dur');
  assert.ok(app.includes('AdminOnglets.suivant('), 'navigation par le module');
});

test('clavier : le sens de la flèche (droite ou gauche) est transmis au module', () => {
  const app = fs.readFileSync(path.join(racine, 'app.js'), 'utf8');
  assert.ok(app.includes("event.key === 'ArrowRight' ? 1 : -1"), 'sens selon la touche');
});

test('changement de droits : sanctions_ui.js ramène l’onglet actif caché vers « players »', () => {
  const ui = fs.readFileSync(path.join(racine, 'sanctions_ui.js'), 'utf8');
  assert.ok(ui.includes('apresChangementDroits('), 'décision prise par le module');
  assert.ok(ui.includes("if (cible !== nom && el('tab-' + cible)) { el('tab-' + cible).click(); }"),
    'bascule par le bouton de l’onglet, donc par la logique de app.js');
});

test('chargement : onglets.js est chargé avant sanctions_ui.js', () => {
  const html = fs.readFileSync(path.join(racine, 'index.html'), 'utf8');
  const position = html.indexOf('src="onglets.js"');
  assert.ok(position > 0, 'onglets.js chargé');
  assert.ok(position < html.indexOf('src="sanctions_ui.js"'), 'avant sanctions_ui.js');
});
