'use strict';
// gf_killcam : HUD de la video, copie du HUD du jeu (gf_ui).
// Lancer depuis la racine : node --test tests/js/killcam_hud_dessin.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const RES = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]');
globalThis.Path2D = class { constructor(trace) { this.trace = trace; } };
const Dessin = require(path.join(RES, 'gf_killcam', 'html', 'hud_dessin.js'));
const APP = fs.readFileSync(path.join(RES, 'gf_ui', 'html', 'app.js'), 'utf8');
const PAGE = fs.readFileSync(path.join(RES, 'gf_ui', 'html', 'index.html'), 'utf8');

/* Faux contexte : suit les transformations et rend des coordonnees en pixels
   CSS du repere 1920x1080 (l echelle de la video est retiree). */
function creerCtx(echelle, options) {
  const opts = options || {};
  const ops = [];
  let m = [1, 0, 0, 1, 0, 0];
  let alpha = 1;
  const pile = [];
  const mul = (n) => {
    m = [m[0] * n[0] + m[2] * n[1], m[1] * n[0] + m[3] * n[1], m[0] * n[2] + m[2] * n[3],
      m[1] * n[2] + m[3] * n[3], m[0] * n[4] + m[2] * n[5] + m[4], m[1] * n[4] + m[3] * n[5] + m[5]];
  };
  const pt = (x, y) => [(m[0] * x + m[2] * y + m[4]) / echelle, (m[1] * x + m[3] * y + m[5]) / echelle];
  const noter = (op, extra) => ops.push(Object.assign({ op, alpha: ctx.globalAlpha }, extra));
  const ctx = {
    letterSpacing: '0px', globalAlpha: 1, textRendering: 'auto',
    save() { pile.push([m.slice(), ctx.globalAlpha]); },
    restore() { [m, alpha] = pile.pop(); ctx.globalAlpha = alpha; },
    scale(x, y) { mul([x, 0, 0, y, 0, 0]); },
    translate(x, y) { mul([1, 0, 0, 1, x, y]); },
    rotate(a) { mul([Math.cos(a), Math.sin(a), -Math.sin(a), Math.cos(a), 0, 0]); },
    transform(...n) { mul(n); },
    beginPath() { ctx.points = []; }, closePath() {}, clip() {},
    moveTo(x, y) { ctx.points.push(pt(x, y)); }, lineTo(x, y) { ctx.points.push(pt(x, y)); },
    rect(x, y) { ctx.points.push(pt(x, y)); },
    arc(x, y, r) { noter('arc', { p: pt(x, y), r }); },
    fill(trace) { noter('fill', { trace: trace && trace.trace, c: ctx.fillStyle, points: ctx.points }); },
    stroke(trace) { noter('stroke', { trace: trace && trace.trace, c: ctx.strokeStyle }); },
    fillRect(x, y, l, h) {
      const a = pt(x, y);
      noter('fillRect', { x: a[0], y: a[1], l, h, c: ctx.fillStyle });
    },
    drawImage(img, x, y, l, h) { noter('drawImage', { img, p: pt(x, y), l, h }); },
    measureText(t) {
      const taille = parseFloat(/([0-9.]+)px/.exec(ctx.font)[1]);
      return { width: String(t).length * (taille * 0.45 + (parseFloat(ctx.letterSpacing) || 0)) };
    },
    fillText(t, x, y) {
      if (opts.leve) throw new Error('fillText');
      noter('texte', { t, p: pt(x, y), l: ctx.measureText(t).width, c: ctx.fillStyle, police: ctx.font });
    }
  };
  return { ctx, ops, pile };
}

function dessiner(vue, photos, l, h) {
  const k = (h || 1080) / 1080;
  const r = creerCtx(k);
  Dessin.dessiner(r.ctx, vue, l || 1920, h || 1080, photos);
  assert.equal(r.pile.length, 0, 'save et restore equilibres');
  return r.ops;
}
const textes = ops => ops.filter(o => o.op === 'texte').map(o => o.t);
const trouver = (ops, t) => {
  const o = ops.filter(x => x.op === 'texte' && x.t === t).pop();
  assert.ok(o, t + ' absent de : ' + textes(ops).join(' | '));
  return o;
};
const couleurDe = (ops, t) => trouver(ops, t).c;

const ATTAQUE = {
  title: 'Attaque de zone · Manche 3',
  subtitle: 'Vinewood  •  Combat  •  Premier à 5 manches gagnées  •  Chrono en pause',
  timer: 47, badge: { text: 'Tu attaques', color: '#ff5a5f' },
  left: { label: 'Équipe Rouge', value: 2, sub: '3 / 5 en vie', color: '#ff5a5f' },
  right: { label: 'Équipe Bleue', value: 4, sub: '5 / 5 en vie', color: '#4ea8ff' }
};
const COMPLET = {
  hud: ATTAQUE,
  vitals: { health: 72, armour: 35 },
  items: [{ id: 'bandage', key: '3', label: 'Bandage', count: 2 }, { id: 'kevlar', key: '4', label: 'Kevlar', count: 0 }],
  weapons: [{ key: '1', name: 'A', clip: 24, clipMax: 30, active: true }, { key: '2', name: 'B', active: false }],
  killfeed: [{ killer: 'T'.repeat(64), victim: 'V'.repeat(64), killerTeam: 'A', victimTeam: 'B', involvesMe: true }],
  notifs: [{ text: 'Bonjour', title: 'Info', level: 'error' }, { text: 'x', clovers: 1250, reason: 'Élimination', mult: 2.5 }],
  hits: [{ damage: 34 }, { damage: 51, fatal: true }],
  marqueur: { fatal: true }, medaille: { count: 2, victim: 'Player34' },
  annonce: { title: 'Manche 3', subtitle: 'Attaque la zone' },
  classement: { title: 'Redzone', columns: ['Rang', 'Joueur'], rows: [{ cells: ['#1', 'Warden'], color: '#3dff57' }] }
};

test('les tracés des icônes sont ceux de la page du jeu', () => {
  const dessines = dessiner(Object.assign({}, COMPLET, {
    killfeed: [{ killer: 'a', victim: 'b' }, { victim: 'c' }]
  })).filter(o => o.trace).map(o => o.trace);
  assert.ok(dessines.length > 8);
  for (const trace of new Set(dessines)) {
    assert.ok(APP.includes(trace) || PAGE.includes(trace), 'trace inconnu de gf_ui : ' + trace.slice(0, 30));
  }
});

test('bandeau : textes entiers en majuscules, polices du jeu, couleurs de cote', () => {
  const ops = dessiner({ hud: ATTAQUE });
  for (const t of ['ATTAQUE DE ZONE · MANCHE 3', '0:47', 'ÉQUIPE ROUGE', 'ÉQUIPE BLEUE', '3 / 5 en vie',
    'TU ATTAQUES', '2', '4', 'Vinewood • Combat • Premier à 5 manches gagnées • Chrono en pause']) trouver(ops, t);
  assert.match(trouver(ops, '0:47').police, /^italic 800 48px "Saira Condensed"/);
  assert.match(trouver(ops, 'TU ATTAQUES').police, /^700 12px "JetBrains Mono"/);
  for (const c of ['#ff5a5f', '#4ea8ff']) {
    const bloc = ops.find(o => o.op === 'fillRect' && o.c === c);
    assert.deepEqual([bloc.l, bloc.h, bloc.y], [82, 76, 19]);
  }
});

test('bandeau centre, et cotes absents : centre seul', () => {
  const milieu = o => o.p[0] + o.l / 2;
  assert.ok(Math.abs(milieu(trouver(dessiner({ hud: ATTAQUE }), '0:47')) - 960) < 0.01);
  const seul = dessiner({ hud: { title: 'T', timer: 5 } });
  assert.ok(Math.abs(milieu(trouver(seul, '0:05')) - 960) < 0.01);
  assert.equal(seul.filter(o => o.op === 'fillRect' && o.l === 82).length, 0);
});

test('chrono : rouge a 10 s, blanc a 11 s, absent sans valeur', () => {
  assert.equal(couleurDe(dessiner({ hud: { title: '', timer: 10 } }), '0:10'), '#ff4d5e');
  assert.equal(couleurDe(dessiner({ hud: { title: '', timer: 11 } }), '0:11'), '#e9eeea');
  assert.deepEqual(textes(dessiner({ hud: { title: 'T', timer: null } })), ['T']);
});

test('vie : rouge a 25, verte a 26, attenuee a 0 ; kevlar bleu', () => {
  const c = v => couleurDe(dessiner({ vitals: { health: v, armour: 50 } }), String(v));
  assert.equal(c(25), '#ff4d5e');
  assert.equal(c(26), '#e9eeea');
  assert.equal(trouver(dessiner({ vitals: { health: 0, armour: 50 } }), '0').alpha, 0.45);
  assert.ok(dessiner({ vitals: { health: 50, armour: 50 } }).some(o => o.op === 'fillRect' && o.c === '#4ea8ff' && o.h === 10));
});

test('barres : 10 segments de 28, remplis selon la valeur', () => {
  const ops = dessiner({ vitals: { health: 75, armour: 0 } });
  const fonds = ops.filter(o => o.op === 'fillRect' && o.c === 'rgba(233,238,234,0.12)');
  assert.equal(fonds.length, 20);
  assert.ok(fonds.every(o => Math.abs(o.l - 28) < 0.01));
  const pleins = ops.filter(o => o.op === 'fillRect' && o.c === '#3dff57' && o.h === 14);
  assert.deepEqual(pleins.map(o => Math.round(o.l * 10) / 10), [28, 28, 28, 28, 28, 28, 28, 15.5]);
});

test('objets : compte, etat vide, plaque et tuiles centrees ensemble', () => {
  const ops = dessiner({ vitals: { health: 50, armour: 50 }, items: COMPLET.items });
  assert.equal(couleurDe(ops, '×2'), '#e9eeea');
  assert.equal(couleurDe(ops, '×0'), '#ff7a87');
  assert.equal(trouver(ops, 'KEVLAR').alpha, 0.4, 'nom de l objet vide attenue');
  const fonds = ops.filter(o => o.op === 'fillRect' && o.c === 'rgba(8,13,10,0.84)');
  assert.deepEqual(fonds.map(o => [Math.round(o.x), o.l]), [[640, 460], [1106, 84], [1196, 84]]);
});

test('armes : active a droite en grand, munitions, seuils rouges', () => {
  const tir = (clip, clipMax) => dessiner({ weapons: [{ key: '1', name: 'A', clip, clipMax, active: true }] });
  trouver(tir(24, 30), '/ ∞');
  assert.equal(couleurDe(tir(9, 30), '9'), '#e9eeea');
  assert.equal(couleurDe(tir(8, 30), '8'), '#ff4d5e');
  assert.equal(couleurDe(tir(0, 0), '0'), '#ff4d5e');
  const cercles = dessiner({ weapons: COMPLET.weapons }).filter(o => o.op === 'arc');
  assert.ok(cercles.some(o => o.r === 80 && o.p[0] === 1800 && o.p[1] === 960));
  assert.ok(cercles.some(o => o.r === 36 && o.p[0] === 1668 && o.p[1] === 988));
});

test('photo d arme si elle est prete, silhouette sinon, meme si la lecture leve', () => {
  const img = { width: 256, height: 128 };
  const arme = { weapons: [{ key: '1', name: 'A', clip: 1, active: true }] };
  const avec = dessiner(arme, nom => (nom === 'A' ? img : null));
  const p = avec.find(o => o.op === 'drawImage');
  assert.equal(p.img, img);
  assert.deepEqual([p.l, p.h], [128, 64]);
  assert.equal(avec.filter(o => o.trace).length, 0);
  for (const f of [null, () => null, () => { throw new Error('x'); }]) {
    const sans = dessiner(arme, f);
    assert.equal(sans.filter(o => o.op === 'drawImage').length, 0);
    assert.equal(sans.filter(o => o.trace).length, 1);
  }
});

test('kill feed : icone entre les noms, equipes, coupe a 220, crane sans tueur, filet vert', () => {
  const ops = dessiner({ killfeed: [{ killer: 'K', killerTeam: 'A', victim: 'V'.repeat(64), victimTeam: 'B', weaponLabel: 'Fusil', involvesMe: true }, { victim: 'Seul' }] });
  assert.equal(couleurDe(ops, 'K'), '#ff5a5f');
  const v = ops.find(o => o.op === 'texte' && /^V+…$/.test(o.t));
  assert.ok(v && v.l <= 220 && v.c === '#4ea8ff');
  assert.ok(!textes(ops).some(t => t.includes('Fusil')), 'le jeu n ecrit pas le nom de l arme');
  assert.equal(couleurDe(ops, 'Seul'), '#e9eeea');
  const filets = ops.filter(o => o.op === 'fillRect' && o.l === 3).map(o => [Math.round(o.x + o.l), o.c]);
  assert.deepEqual(filets, [[1896, '#3dff57'], [1896, 'rgba(233,238,234,0.18)']]);
});

test('trefles au-dessus des notifications, la plus recente en haut, trois au plus', () => {
  const notifs = [{ text: 'Note', level: 'info' }];
  for (let i = 1; i <= 4; i += 1) notifs.push({ text: 'x', clovers: i, reason: 'M' + i });
  const ops = dessiner({ notifs });
  assert.ok(!textes(ops).includes('+1'));
  const y = t => trouver(ops, t).p[1];
  assert.ok(y('+4') < y('+3') && y('+3') < y('+2') && y('+2') < y('Note'));
  const un = dessiner({ notifs: [{ text: 'Bonus', clovers: 1250, mult: 2.5 }] });
  for (const t of ['+1 250', 'TRÈFLES', 'Bonus', 'x2,5']) trouver(un, t);
  trouver(dessiner({ notifs: [{ text: 'x', clovers: 1 }] }), 'TRÈFLE');
});

test('notification longue : plusieurs lignes, jamais plus de 300', () => {
  const ops = dessiner({ notifs: [{ text: 'mot '.repeat(30), title: 'T', level: 'success' }] });
  assert.ok(textes(ops).filter(t => t.startsWith('mot')).length > 1);
  assert.ok(ops.filter(o => o.op === 'fillRect').every(o => o.x + o.l <= 324.01));
});

test('touches : marqueur a part, degats empiles, zero absent', () => {
  const ops = dessiner({ hits: [{ damage: 34 }, { damage: 51, fatal: true }, { damage: 0 }] });
  assert.deepEqual([...new Set(textes(ops))], ['34', '51']);
  assert.equal(couleurDe(ops, '51'), '#ff4d5e');
  assert.ok(trouver(ops, '51').p[1] < trouver(ops, '34').p[1] - 20);
  const traits = f => dessiner({ marqueur: { fatal: f } }).filter(o => o.c === (f ? '#ff4d5e' : '#e9eeea'));
  assert.equal(traits(false).length, 4);
  assert.equal(traits(true).length, 4);
});

test('medaille : textes et couleurs de la page du jeu', () => {
  const cas = { 1: ['ÉLIMINÉ', '#ffffff', 24], 2: ['DOUBLÉ', '#ffd84d', 40], 6: ['SEXTUPLÉ', '#e23bff', 40], 7: ['INARRÊTABLE ×7', '#b13bff', 40] };
  for (const [n, [t, c, taille]] of Object.entries(cas)) {
    const ops = dessiner({ medaille: { count: Number(n), victim: 'Bob' } });
    assert.equal(couleurDe(ops, t), c);
    assert.ok(trouver(ops, t).police.includes(taille + 'px'));
    trouver(ops, '✖ BOB');
  }
});

test('annonce centree a 30 pour cent, filets verts, sous-titre long entier', () => {
  const long = 'mot '.repeat(40).trim();
  const ops = dessiner({ annonce: { title: 'Manche 3', subtitle: long } });
  trouver(ops, 'MANCHE 3');
  assert.equal(textes(ops).filter(t => t.startsWith('mot')).join(' '), long);
  const filets = ops.filter(o => o.op === 'fillRect' && o.c === '#3dff57');
  assert.equal(filets.length, 2);
  assert.ok(Math.abs((filets[0].y + filets[1].y + 3) / 2 - 324) < 0.01);
});

test('classement : colonnes, couleur de ligne, lignes en trop, tableau vide', () => {
  const ops = dessiner({ classement: COMPLET.classement });
  for (const t of ['REDZONE', 'RANG', 'JOUEUR', '#1', 'Warden']) trouver(ops, t);
  assert.ok(ops.some(o => o.op === 'fillRect' && o.c === '#3dff57' && o.l === 2));
  const rows = Array.from({ length: 64 }, (_, i) => ({ cells: ['n' + i] }));
  const plein = dessiner({ classement: { title: 'T', columns: ['A'], rows } });
  assert.ok(textes(plein).includes('n5') && !textes(plein).includes('n40'));
  assert.ok(plein.filter(o => o.op === 'texte').every(o => o.p[1] < 108 + 864));
  trouver(dessiner({ classement: { title: 'T', columns: [], rows: [] } }), 'Rejoins un mode depuis le lobby (bouton JOUER)');
});

test('rien hors cadre ni dans le coin de l heure, en 720p et en 480p', () => {
  for (const [l, h] of [[1920, 1080], [1280, 720], [854, 480]]) {
    const W = l / (h / 1080);
    for (const o of dessiner(COMPLET, null, l, h)) {
      const [x, y] = o.op === 'fillRect' ? [o.x, o.y] : o.p || [500, 500];
      assert.ok(x >= 0 && x <= W && y >= 0 && y <= 1080, o.op + ' ' + x + ' ' + y);
      assert.ok(!(x < 345 && y < 90), 'coin de l heure');
    }
  }
});

test('meme dessin en 720p et en 1080p', () => {
  const a = dessiner(COMPLET).filter(o => o.op === 'texte');
  const b = dessiner(COMPLET, null, 1280, 720).filter(o => o.op === 'texte');
  assert.deepEqual(b.map(o => o.t), a.map(o => o.t));
  a.forEach((o, i) => o.p.forEach((v, j) => assert.ok(Math.abs(v - b[i].p[j]) < 0.01, o.t)));
});

test('vue vide ou hostile : aucune exception, aucun dessin parasite', () => {
  for (const v of [null, undefined, 5, [], {}, { hud: 5, vitals: 'x', items: 3, weapons: {}, killfeed: 'k', notifs: 1, hits: {}, medaille: [], annonce: 2, classement: 'z' }]) {
    assert.deepEqual(dessiner(v), []);
  }
  dessiner({ hud: { left: {}, right: {}, badge: 4, timer: 'x' }, vitals: {}, items: [null, {}, { id: '__proto__' }], weapons: [null, {}], killfeed: [null, {}], notifs: [null, {}], hits: [null, { damage: 'x' }], medaille: {}, annonce: {}, classement: { rows: [null, {}] } });
  for (const t of [[0, 720], [NaN, 720], [1280, -1]]) {
    const r = creerCtx(1);
    Dessin.dessiner(r.ctx, COMPLET, t[0], t[1]);
    assert.deepEqual(r.ops, []);
  }
});

test('un contexte qui leve laisse save et restore equilibres', () => {
  const r = creerCtx(1, { leve: true });
  assert.throws(() => Dessin.dessiner(r.ctx, { hud: { title: 'T' } }, 1920, 1080));
  assert.equal(r.pile.length, 0);
});
