'use strict';
// Paramètres du lobby (gf_lobby/html/js/parametres.js) : quatre onglets (SON,
// AFFICHAGE, COMMANDES, VISEUR). Un interrupteur n'affiche que ce que le jeu a
// confirmé ; un texte reçu reste du texte, jamais du HTML.
// Lancer depuis la racine : node --test tests/js/lobby_parametres.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { chercher, creerLobby } = require('./lib/faux_dom.js');

const PARAMETRES_JS = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_lobby', 'html', 'js', 'parametres.js');
const Parametres = require(PARAMETRES_JS);

const PREFS = { hitmarker: true, killfeed: true, killcam: true };
const TOUCHES = [
  { libelle: 'Arme 1', touche: 'A', fixe: false },
  { libelle: 'Bandage', touche: '3', mode: 'Attaque de zone', fixe: false },
  { libelle: 'Menu pause', touche: 'ÉCHAP', fixe: true },
];

// Réponse immédiate d'un callback Lua, comme une promesse déjà résolue.
const reponse = (valeur) => ({ then(fn) { fn(valeur); return this; } });
// Réponse qui n'arrive jamais (jeu occupé).
const attente = () => ({ then() { return this; } });

// Fausse LobbyMusique : elle parle en crans du curseur (0 à 100), comme la vraie.
function musique({ disponible = true, cran = 20, muet = false } = {}) {
  const etat = { disponible, cran, muet };
  const abonnes = [];
  return {
    reglages: [],
    bascules: 0,
    etat: () => ({ disponible: etat.disponible, volume: Math.pow(etat.cran / 100, 2.2), cran: etat.cran, muet: etat.muet }),
    reglerCran(c) { this.reglages.push(c); etat.cran = c; etat.muet = false; abonnes.forEach((fn) => fn()); },
    basculer() { this.bascules += 1; etat.muet = !etat.muet; abonnes.forEach((fn) => fn()); },
    abonner(fn) { abonnes.push(fn); },
  };
}

// Ouvre les Paramètres comme hub.js : un corps, une barre d'onglets, un jeu qui répond.
function ouvrir({ reponses = {}, son = musique(), visible = () => true } = {}) {
  const lobby = creerLobby();
  const defaut = {
    settingsGet: () => reponse({ ok: true, prefs: PREFS, touches: TOUCHES, viseur: true }),
    settingsSet: (charge) => reponse({ ok: true, prefs: Object.assign({}, PREFS, { [charge.key]: charge.value }) }),
    settingsCrosshair: () => reponse({ ok: true, ouvert: true }),
  };
  lobby.send = (nom, charge) => {
    lobby.envois.push({ nom, charge });
    const fabrique = reponses[nom] || defaut[nom];
    return fabrique ? fabrique(charge) : reponse({ ok: false });
  };
  const corps = lobby.el('div', 'hub-body');
  const onglets = { liste: [], actif: null, choisir: null };
  const setTabs = (liste, actif, choisir) => { onglets.liste = liste; onglets.actif = actif; onglets.choisir = choisir; };
  Parametres.afficher({ Lobby: lobby, body: corps, setTabs, musique: son, visible });
  return { lobby, corps, onglets, son };
}

const envoyes = (lobby, nom) => lobby.envois.filter((e) => e.nom === nom);
const lignes = (corps) => chercher(corps, '.set-row');
const interrupteurs = (corps) => chercher(corps, '.set-switch');

// ------------------------------------------------------------------ fonctions pures
test('quatre onglets, dans l\'ordre', () => {
  assert.deepEqual(Parametres.ONGLETS.map((o) => o.id), ['son', 'affichage', 'commandes', 'viseur']);
  assert.deepEqual(Parametres.ONGLETS.map((o) => o.label), ['SON', 'AFFICHAGE', 'COMMANDES', 'VISEUR']);
});

test('réglages d\'affichage : tout est actif sauf ce qui vaut exactement false', () => {
  const tout = Parametres.reglagesAffichage(null);
  assert.deepEqual(tout.map((r) => r.cle), ['hitmarker', 'killfeed', 'killcam']);
  assert.ok(tout.every((r) => r.actif === true));
  assert.ok(tout.every((r) => typeof r.titre === 'string' && r.titre && typeof r.aide === 'string' && r.aide));

  const partiel = Parametres.reglagesAffichage({ hitmarker: false, killfeed: 0, killcam: 'non' });
  assert.deepEqual(partiel.map((r) => r.actif), [false, true, true]);
  assert.deepEqual(Parametres.reglagesAffichage([]).map((r) => r.actif), [true, true, true]);
});

test('touches reçues : seules les lignes lisibles passent, bornées', () => {
  assert.deepEqual(Parametres.lignesTouches(null), []);
  assert.deepEqual(Parametres.lignesTouches('x'), []);
  const propres = Parametres.lignesTouches([
    { libelle: 'Arme 1', touche: 'A', fixe: false },
    { libelle: 'Bandage', touche: '3', mode: 'Attaque de zone' },
    { libelle: '', touche: 'A' },
    { libelle: 'Sans touche' },
    null,
    'x',
    { libelle: 'L'.repeat(80), touche: 'T'.repeat(40), mode: 12, fixe: 'oui' },
  ]);
  assert.equal(propres.length, 3);
  assert.deepEqual(propres[0], { libelle: 'Arme 1', touche: 'A', mode: '', fixe: false });
  assert.deepEqual(propres[1], { libelle: 'Bandage', touche: '3', mode: 'Attaque de zone', fixe: false });
  assert.equal(propres[2].libelle.length, 48);
  assert.equal(propres[2].touche.length, 16);
  assert.equal(propres[2].mode, '');
  assert.equal(propres[2].fixe, false);
});

test('pourcentage du cran du curseur, borné, avec une espace insécable', () => {
  assert.equal(Parametres.pourcentage(0), '0 %');
  assert.equal(Parametres.pourcentage(20), '20 %');
  assert.equal(Parametres.pourcentage(55.5), '56 %');
  assert.equal(Parametres.pourcentage(100), '100 %');
  assert.equal(Parametres.pourcentage(300), '100 %');
  assert.equal(Parametres.pourcentage(-1), '0 %');
  assert.equal(Parametres.pourcentage(NaN), '0 %');
  assert.equal(Parametres.pourcentage('x'), '0 %');
});

// ------------------------------------------------------------------ fenêtre
test('la vue ne fabrique jamais de HTML à partir de données reçues', () => {
  const source = fs.readFileSync(PARAMETRES_JS, 'utf8');
  assert.doesNotMatch(source, /innerHTML|outerHTML|insertAdjacentHTML|document\.write/);
});

test('ouverture : quatre onglets, SON affiché, état demandé une fois au jeu', () => {
  const { lobby, onglets } = ouvrir();
  assert.deepEqual(onglets.liste.map((o) => o.label), ['SON', 'AFFICHAGE', 'COMMANDES', 'VISEUR']);
  assert.equal(onglets.actif, 'son');
  assert.equal(envoyes(lobby, 'settingsGet').length, 1);
});

test('SON : le curseur reprend le cran de la musique et le règle', () => {
  const { corps, son } = ouvrir({ son: musique({ cran: 20 }) });
  const curseur = chercher(corps, '.set-range')[0];
  assert.ok(curseur, 'curseur de volume absent');
  assert.equal(curseur.value, '20');
  assert.ok(corps.textContent.includes('20 %'));

  curseur.value = '55';
  curseur.ecouteurs.input.forEach((fn) => fn({ type: 'input' }));
  assert.deepEqual(son.reglages, [55]);
  assert.ok(corps.textContent.includes('55 %'), 'la valeur affichée suit le curseur');
});

test('SON : le bouton coupe et remet la musique', () => {
  const { corps, son } = ouvrir();
  const bouton = () => chercher(corps, '.set-mute')[0];
  assert.equal(bouton().textContent, 'COUPER');
  bouton().click();
  assert.equal(son.bascules, 1);
  assert.equal(bouton().textContent, 'REMETTRE');
});

// Le niveau rempli est un élément à part (la charte interdit le dégradé sur un
// contrôle) : la piste porte --niveau, que la feuille de style lit.
test('SON : le niveau de la piste suit le volume et tombe à zéro son coupé', () => {
  const { corps } = ouvrir({ son: musique({ cran: 20 }) });
  const piste = chercher(corps, '.set-piste')[0];
  assert.ok(piste, 'piste du curseur absente');
  assert.equal(chercher(piste, '.set-niveau').length, 1);
  assert.equal(chercher(piste, '.set-range').length, 1);
  assert.equal(piste.style.getPropertyValue('--niveau'), '20%');

  const curseur = chercher(corps, '.set-range')[0];
  curseur.value = '55';
  curseur.ecouteurs.input.forEach((fn) => fn({ type: 'input' }));
  assert.equal(piste.style.getPropertyValue('--niveau'), '55%');

  chercher(corps, '.set-mute')[0].click();
  assert.equal(piste.style.getPropertyValue('--niveau'), '0%');
  assert.equal(curseur.value, '55', 'le volume réglé reste affiché sur le curseur');
});

test('SON : sans morceau installé, pas de curseur mais une explication', () => {
  const { corps } = ouvrir({ son: musique({ disponible: false }) });
  assert.equal(chercher(corps, '.set-range').length, 0);
  assert.equal(chercher(corps, '.hub-empty').length, 1);
});

test('AFFICHAGE : trois interrupteurs, dans l\'état confirmé par le jeu', () => {
  const { corps, onglets } = ouvrir({
    reponses: { settingsGet: () => reponse({ ok: true, prefs: { hitmarker: true, killfeed: false, killcam: true }, touches: [], viseur: true }) },
  });
  onglets.choisir('affichage');
  assert.equal(onglets.actif, 'affichage');
  const boutons = interrupteurs(corps);
  assert.equal(boutons.length, 3);
  assert.deepEqual(boutons.map((b) => b.attributs.role), ['switch', 'switch', 'switch']);
  assert.deepEqual(boutons.map((b) => b.attributs['aria-checked']), ['true', 'false', 'true']);
  assert.equal(lignes(corps).length, 3);
});

test('AFFICHAGE : un clic envoie le changement et affiche la réponse du jeu', () => {
  const { lobby, corps, onglets } = ouvrir();
  onglets.choisir('affichage');
  interrupteurs(corps)[1].click();
  assert.deepEqual(envoyes(lobby, 'settingsSet').map((e) => e.charge), [{ key: 'killfeed', value: false }]);
  assert.deepEqual(interrupteurs(corps).map((b) => b.attributs['aria-checked']), ['true', 'false', 'true']);

  interrupteurs(corps)[1].click();
  assert.deepEqual(envoyes(lobby, 'settingsSet')[1].charge, { key: 'killfeed', value: true });
  assert.deepEqual(interrupteurs(corps).map((b) => b.attributs['aria-checked']), ['true', 'true', 'true']);
});

test('AFFICHAGE : l\'interrupteur ne devance pas le jeu, et un refus est dit', () => {
  const { lobby, corps, onglets } = ouvrir({ reponses: { settingsSet: () => attente() } });
  onglets.choisir('affichage');
  interrupteurs(corps)[2].click();
  assert.equal(interrupteurs(corps)[2].attributs['aria-checked'], 'true', 'changé avant la réponse du jeu');
  assert.equal(interrupteurs(corps)[2].disabled, true, 'second clic possible pendant l\'attente');

  const refus = ouvrir({ reponses: { settingsSet: () => reponse({ ok: false, error: 'callback_unreachable' }) } });
  refus.onglets.choisir('affichage');
  interrupteurs(refus.corps)[0].click();
  assert.equal(interrupteurs(refus.corps)[0].attributs['aria-checked'], 'true');
  assert.equal(refus.lobby.toasts.length, 1);
  assert.equal(refus.lobby.toasts[0].type, 'error');
  assert.equal(lobby.toasts.length, 0);
});

test('AFFICHAGE et COMMANDES : « Chargement » tant que le jeu n\'a pas répondu', () => {
  const { corps, onglets } = ouvrir({ reponses: { settingsGet: () => attente() } });
  onglets.choisir('affichage');
  assert.equal(interrupteurs(corps).length, 0);
  assert.equal(chercher(corps, '.hub-empty').length, 1);
  onglets.choisir('commandes');
  assert.equal(chercher(corps, '.set-key').length, 0);
  assert.equal(chercher(corps, '.hub-empty').length, 1);
});

test('COMMANDES : une ligne par touche, le texte reçu reste du texte', () => {
  const hostile = [{ libelle: '<img src=x onerror=alert(1)>', touche: '<b>', fixe: false }].concat(TOUCHES);
  const { corps, onglets } = ouvrir({
    reponses: { settingsGet: () => reponse({ ok: true, prefs: PREFS, touches: hostile, viseur: true }) },
  });
  onglets.choisir('commandes');
  const touches = chercher(corps, '.set-key');
  assert.deepEqual(touches.map((t) => t.textContent), ['<b>', 'A', '3', 'ÉCHAP']);
  assert.ok(corps.textContent.includes('<img src=x onerror=alert(1)>'));
  assert.ok(corps.textContent.includes('Attaque de zone'));
  assert.ok(corps.textContent.includes('Raccourcis clavier'), 'où changer une touche n\'est pas dit');
  assert.equal(interrupteurs(corps).length, 0);
});

test('VISEUR : le bouton ouvre l\'éditeur du menu pause', () => {
  const { lobby, corps, onglets } = ouvrir();
  onglets.choisir('viseur');
  const bouton = chercher(corps, '.set-viseur')[0];
  assert.ok(bouton, 'bouton du viseur absent');
  assert.equal(bouton.disabled, false);
  bouton.click();
  assert.equal(envoyes(lobby, 'settingsCrosshair').length, 1);
  assert.equal(lobby.toasts.length, 0);
});

test('VISEUR : indisponible sans menu pause, et un refus est dit', () => {
  const sans = ouvrir({
    reponses: { settingsGet: () => reponse({ ok: true, prefs: PREFS, touches: TOUCHES, viseur: false }) },
  });
  sans.onglets.choisir('viseur');
  assert.equal(chercher(sans.corps, '.set-viseur')[0].disabled, true);

  const refus = ouvrir({ reponses: { settingsCrosshair: () => reponse({ ok: true, ouvert: false }) } });
  refus.onglets.choisir('viseur');
  chercher(refus.corps, '.set-viseur')[0].click();
  assert.equal(refus.lobby.toasts.length, 1);
});

test('une réponse tardive ne redessine rien si la fenêtre a changé de vue', () => {
  let tardive = null;
  let visible = true;
  const { corps, onglets } = ouvrir({
    reponses: { settingsGet: () => ({ then(fn) { tardive = fn; return this; } }) },
    visible: () => visible,
  });
  onglets.choisir('affichage');
  visible = false;
  corps.replaceChildren();
  tardive({ ok: true, prefs: PREFS, touches: TOUCHES, viseur: true });
  assert.equal(corps.enfants.length, 0);
});
