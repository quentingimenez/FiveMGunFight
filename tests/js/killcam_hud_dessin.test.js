'use strict';
// gf_killcam NUI : dessin du HUD de la killcam sur un ctx factice.
// Lancer depuis la racine : node --test tests/js/killcam_hud_dessin.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');

const HTML = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]',
  'gf_killcam', 'html');
const Dessin = require(path.join(HTML, 'hud_dessin.js'));

/* Faux contexte 2D : enregistre chaque appel et l etat des styles au moment
   de l appel. measureText renvoie une largeur deterministe. */
function creerCtx(options = {}) {
  const ops = [];
  const ctx = {
    fillStyle: '#000000',
    strokeStyle: '#000000',
    lineWidth: 1,
    font: '10px sans-serif',
    textAlign: 'left',
    textBaseline: 'alphabetic',
    globalAlpha: 1,
    save() {
      ops.push({ op: 'save', args: [] });
    },
    restore() {
      ops.push({ op: 'restore', args: [] });
    },
    fillRect(x, y, w, h) {
      ops.push({ op: 'fillRect', args: [x, y, w, h], fillStyle: this.fillStyle });
      if (options.throwOn === 'fillRect') throw new Error('fillRect');
    },
    fillText(t, x, y) {
      ops.push({ op: 'fillText', args: [t, x, y], fillStyle: this.fillStyle, font: this.font });
      if (options.throwOn === 'fillText') throw new Error('fillText');
    },
    strokeRect(x, y, w, h) {
      ops.push({ op: 'strokeRect', args: [x, y, w, h], strokeStyle: this.strokeStyle });
      if (options.throwOn === 'strokeRect') throw new Error('strokeRect');
    },
    beginPath() {
      ops.push({ op: 'beginPath', args: [] });
    },
    moveTo(x, y) {
      ops.push({ op: 'moveTo', args: [x, y] });
    },
    lineTo(x, y) {
      ops.push({ op: 'lineTo', args: [x, y] });
    },
    stroke() {
      ops.push({ op: 'stroke', args: [], strokeStyle: this.strokeStyle });
    },
    measureText(t) {
      ops.push({ op: 'measureText', args: [String(t)] });
      if (options.throwOn === 'measureText') throw new Error('measureText');
      /* Largeur moyenne mesuree de Segoe UI gras : 0,56 fois la taille. */
      const taille = parseFloat(/([0-9.]+)px/.exec(this.font || '')?.[1] || '0');
      return { width: String(t).length * taille * 0.56 };
    }
  };
  return { ctx, ops };
}

function textes(ops) {
  return ops.filter(o => o.op === 'fillText').map(o => o.args[0]);
}

function styles(ops, op, prop) {
  return new Set(ops.filter(o => o.op === op).map(o => o[prop]));
}

function compte(ops, op) {
  return ops.filter(o => o.op === op).length;
}

function verifierCadre(ops, largeur, hauteur) {
  ops.forEach((o, index) => {
    if (o.op === 'fillRect' || o.op === 'strokeRect') {
      const [x, y, w, h] = o.args;
      o.args.forEach(n => assert.ok(Number.isFinite(n), o.op + ' ' + index + ' : nombre fini'));
      assert.ok(w >= 0 && h >= 0, o.op + ' ' + index + ' : taille positive');
      assert.ok(x >= 0 && x <= largeur, o.op + ' ' + index + ' : x dans le cadre');
      assert.ok(y >= 0 && y <= hauteur, o.op + ' ' + index + ' : y dans le cadre');
      assert.ok(x + w <= largeur + 1e-9, o.op + ' ' + index + ' : bord droit dans le cadre');
      assert.ok(y + h <= hauteur + 1e-9, o.op + ' ' + index + ' : bord bas dans le cadre');
    } else if (o.op === 'fillText' || o.op === 'moveTo' || o.op === 'lineTo') {
      const x = o.op === 'fillText' ? o.args[1] : o.args[0];
      const y = o.op === 'fillText' ? o.args[2] : o.args[1];
      assert.ok(Number.isFinite(x) && Number.isFinite(y), o.op + ' ' + index + ' : coordonnees finies');
      assert.ok(x >= 0 && x <= largeur, o.op + ' ' + index + ' : x dans le cadre');
      assert.ok(y >= 0 && y <= hauteur, o.op + ' ' + index + ' : y dans le cadre');
    }
  });
}

function verifierEquilibre(ops) {
  assert.equal(compte(ops, 'save'), compte(ops, 'restore'), 'save/restore equilibres');
}

test('vue null : aucun appel au ctx', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, null, 854, 480);
  assert.equal(ops.length, 0);
});

test('vue vide : rien de dessine, save/restore equilibres', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {}, 854, 480);
  for (const op of ['fillRect', 'fillText', 'strokeRect', 'moveTo', 'lineTo', 'stroke']) {
    assert.equal(compte(ops, op), 0, op);
  }
  verifierEquilibre(ops);
});

test('hud complet : cotes, centre, timer rouge, sous-titre et badge', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    hud: {
      title: 'TITRE',
      subtitle: 'SOUS-TITRE',
      timer: 7,
      badge: { text: 'BADGE', color: '#abcdef' },
      left: { label: 'ALPHA', sub: '2', value: '10', color: '#ff5a5f' },
      right: { label: 'BRAVO', sub: '1', value: '4', color: '#4ea8ff' }
    }
  }, 854, 480);

  const joint = textes(ops).join('|');
  for (const attendu of ['TITRE', 'SOUS-TITRE', '0:07', 'BADGE', 'ALPHA', 'BRAVO', '10', '4']) {
    assert.ok(joint.includes(attendu), attendu);
  }
  const couleurs = new Set([
    ...styles(ops, 'fillRect', 'fillStyle'),
    ...styles(ops, 'fillText', 'fillStyle')
  ]);
  assert.ok(couleurs.has('#ff4d5e'), 'timer rouge a 7 s');
  assert.ok(couleurs.has('#ff5a5f'), 'bloc gauche colore');
  assert.ok(couleurs.has('#4ea8ff'), 'bloc droit colore');
  ops.filter(o => o.op === 'fillText').forEach(o => {
    assert.ok(o.font.includes('Segoe UI') && o.font.includes('bold'), 'police du HUD');
  });
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('hud sans cotes : centre seul, pas de bloc lateral', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, { hud: { title: 'CENTRE', timer: 65 } }, 854, 480);
  const joint = textes(ops).join('|');
  assert.ok(joint.includes('CENTRE'));
  assert.ok(joint.includes('1:05'));
  assert.ok(!joint.includes('ALPHA'));
  assert.ok(!styles(ops, 'fillRect', 'fillStyle').has('#ff5a5f'));
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('bandeau du haut : centre 118, cotes 136 colles, valeur 40 sur bloc colore', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    hud: {
      title: 'TITRE',
      subtitle: 'SOUS-TITRE',
      timer: 7,
      badge: { text: 'BADGE', color: '#abcdef' },
      left: { label: 'ALPHA', sub: '2', value: '10', color: '#ff5a5f' },
      right: { label: 'BRAVO', sub: '1', value: '4', color: '#4ea8ff' }
    }
  }, 854, 480);

  const rects = ops.filter(o => o.op === 'fillRect');
  const centre = rects.find(o => Math.abs(o.args[0] - 368) < 1e-9 && Math.abs(o.args[2] - 118) < 1e-9);
  const gauche = rects.find(o => Math.abs(o.args[0] - 232) < 1e-9 && Math.abs(o.args[2] - 136) < 1e-9);
  const droite = rects.find(o => Math.abs(o.args[0] - 486) < 1e-9 && Math.abs(o.args[2] - 136) < 1e-9);
  assert.ok(centre, 'bloc central x 368 largeur 118');
  assert.ok(gauche, 'bloc gauche x 232 largeur 136');
  assert.ok(droite, 'bloc droit x 486 largeur 136');
  assert.equal(gauche.args[0] + gauche.args[2], 368, 'le cote gauche touche le centre');
  assert.equal(droite.args[0], 486, 'le cote droit touche le centre');

  const blocValeurGauche = rects.find(o =>
    Math.abs(o.args[0] - 328) < 1e-9 && Math.abs(o.args[2] - 40) < 1e-9 &&
    o.fillStyle === '#ff5a5f');
  const blocValeurDroit = rects.find(o =>
    Math.abs(o.args[0] - 486) < 1e-9 && Math.abs(o.args[2] - 40) < 1e-9 &&
    o.fillStyle === '#4ea8ff');
  assert.ok(blocValeurGauche, 'valeur gauche sur 40 de large, collee au centre');
  assert.ok(blocValeurDroit, 'valeur droite sur 40 de large, collee au centre');

  const valeurs = ops.filter(o => o.op === 'fillText' && o.fillStyle === '#040705')
    .map(o => o.args[0]);
  assert.ok(valeurs.includes('10'), 'valeur gauche en #040705');
  assert.ok(valeurs.includes('4'), 'valeur droite en #040705');

  const centreTexte = (texte, taille) => {
    const op = ops.find(o => o.op === 'fillText' && o.args[0] === texte);
    assert.ok(op, texte);
    return op.args[1] + String(texte).length * taille * 0.56 / 2;
  };
  assert.ok(Math.abs(centreTexte('TITRE', 11) - 427) < 1e-9, 'titre centre');
  assert.ok(Math.abs(centreTexte('0:07', 20) - 427) < 1e-9, 'chrono centre');

  for (const o of ops) {
    if (o.op === 'fillRect' || o.op === 'strokeRect') {
      assert.ok(!(o.args[0] < 230 && o.args[1] < 60), 'rectangle dans le coin haut gauche');
    }
    if (o.op === 'fillText') {
      assert.ok(!(o.args[1] < 230 && o.args[2] < 60), 'texte dans le coin haut gauche');
    }
  }
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('killfeed : equipes colorees, arme, mort sans tueur et liseré vert', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    killfeed: [
      {
        killer: 'TUEUR', killerTeam: 'A', victim: 'VICTIME', victimTeam: 'B',
        weaponLabel: 'Pistolet', involvesMe: true
      },
      { killer: '', victim: 'SOLO', victimTeam: 'B' }
    ]
  }, 854, 480);

  const joint = textes(ops).join('');
  assert.ok(joint.includes('TUEUR'));
  assert.ok(joint.includes('[Pistolet]'));
  assert.ok(joint.includes(' > '));
  assert.ok(joint.includes('VICTIME'));
  assert.ok(joint.includes('MORT : '));
  assert.ok(joint.includes('SOLO'));
  const couleurs = styles(ops, 'fillText', 'fillStyle');
  assert.ok(couleurs.has('#ff5a5f'), 'equipe A');
  assert.ok(couleurs.has('#4ea8ff'), 'equipe B');
  assert.ok(styles(ops, 'strokeRect', 'strokeStyle').has('#3dff57'), 'liseré involvesMe');
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('notifs a 34 pour cent de hauteur, avec la carte des trefles', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    notifs: [
      { text: 'BIENVENUE', title: 'INFO', level: 'success', duration: 5000, clovers: 0 },
      { text: '', title: '', level: 'info', duration: 5000, clovers: 25 }
    ]
  }, 854, 480);

  const joint = textes(ops).join('|');
  assert.ok(joint.includes('BIENVENUE'));
  assert.ok(joint.includes('INFO'));
  assert.ok(joint.includes('+25 trèfles'));

  const ligne = ops.find(o => o.op === 'fillText' && o.args[0] === 'BIENVENUE');
  assert.ok(ligne);
  assert.ok(ligne.args[2] >= 0.34 * 480 - 20 && ligne.args[2] <= 0.34 * 480 + 40);
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('hits : croix au centre en rouge si fatal et degats empiles', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    marqueur: { fatal: true },
    hits: [{ damage: 42, fatal: true }, { damage: 7, fatal: false }]
  }, 854, 480);

  const joint = textes(ops).join('|');
  assert.ok(joint.includes('42'));
  assert.ok(joint.includes('7'));
  assert.ok(styles(ops, 'stroke', 'strokeStyle').has('#ff4d5e'), 'croix fatale rouge');
  assert.ok(compte(ops, 'moveTo') >= 2);
  assert.ok(compte(ops, 'lineTo') >= 2);
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('medaille : libelles par serie et nom de la victime a 62 pour cent', () => {
  const attendus = {
    1: 'ÉLIMINÉ',
    2: 'DOUBLÉ',
    3: 'TRIPLÉ',
    4: 'QUADRUPLÉ',
    5: 'QUINTUPLÉ',
    6: 'SEXTUPLÉ',
    9: 'INARRÊTABLE x9'
  };
  for (const [count, libelle] of Object.entries(attendus)) {
    const { ctx, ops } = creerCtx();
    Dessin.dessiner(ctx, {
      medaille: { count: Number(count), victim: 'CIBLE', duration: 2600 }
    }, 854, 480);
    const joint = textes(ops).join('|');
    assert.ok(joint.includes(libelle), libelle);
    assert.ok(joint.includes('CIBLE'), 'victime ' + libelle);
    const titre = ops.find(o => o.op === 'fillText' && o.args[0].includes(libelle));
    assert.ok(titre.args[2] >= 0.62 * 480 - 40 && titre.args[2] <= 0.62 * 480 + 40);
    verifierCadre(ops, 854, 480);
    verifierEquilibre(ops);
  }
});

test('annonce centree a 25 pour cent de hauteur', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    annonce: { title: 'ANNONCE', subtitle: 'DETAIL', duration: 3000 }
  }, 854, 480);
  const joint = textes(ops).join('|');
  assert.ok(joint.includes('ANNONCE'));
  assert.ok(joint.includes('DETAIL'));
  const titre = ops.find(o => o.op === 'fillText' && o.args[0] === 'ANNONCE');
  assert.ok(titre.args[2] >= 0.25 * 480 - 30 && titre.args[2] <= 0.25 * 480 + 30);
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('vitals, barres colorees et objets a droite', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    vitals: { health: 10, armour: 50 },
    items: [{ id: 'bandage', key: '4', label: 'BANDAGE', count: 3 }]
  }, 854, 480);

  const joint = textes(ops).join('|');
  assert.ok(joint.includes('VIE 10'));
  assert.ok(joint.includes('KEVLAR 50'));
  assert.ok(joint.includes('4 BANDAGE x3'));
  const couleurs = styles(ops, 'fillRect', 'fillStyle');
  assert.ok(couleurs.has('#ff4d5e'), 'vie basse en rouge');
  assert.ok(couleurs.has('#4ea8ff'), 'barre de kevlar bleue');
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);

  const second = creerCtx();
  Dessin.dessiner(second.ctx, { vitals: { health: 100, armour: 100 } }, 854, 480);
  assert.ok(styles(second.ops, 'fillRect', 'fillStyle').has('#3dff57'), 'vie pleine en vert');
  verifierCadre(second.ops, 854, 480);
  verifierEquilibre(second.ops);
});

test('weapons : une ligne par arme, active surlignee avec le chargeur', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    weapons: [
      { key: '1', name: 'pistol', label: 'PISTOLET', clip: 0, clipMax: 12, active: false },
      { key: '2', name: 'rifle', label: 'FUSIL', clip: 12, clipMax: 30, active: true }
    ]
  }, 854, 480);

  const joint = textes(ops).join('|');
  assert.ok(joint.includes('1 PISTOLET'));
  assert.ok(joint.includes('2 FUSIL 12 / ∞'));
  assert.ok(styles(ops, 'strokeRect', 'strokeStyle').has('#3dff57'), 'arme active surlignee');
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('classement : panneau centre, titre, colonnes, lignes et couleur', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    classement: {
      title: 'CLASSEMENT',
      columns: ['JOUEUR', 'K'],
      rows: [
        { cells: ['ALICE', '10'], color: '#ffd84d' },
        { cells: ['BOB', '7'], color: null }
      ]
    }
  }, 854, 480);

  const joint = textes(ops).join('|');
  for (const attendu of ['CLASSEMENT', 'JOUEUR', 'K', 'ALICE', '10', 'BOB', '7']) {
    assert.ok(joint.includes(attendu), attendu);
  }
  assert.ok(styles(ops, 'fillRect', 'fillStyle').has('#ffd84d'), 'couleur de ligne');
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('vue complete : tout reste dans le cadre et save/restore equilibres', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    hud: {
      title: 'TITRE', subtitle: 'SOUS', timer: 42,
      badge: { text: 'BADGE', color: '#abcdef' },
      left: { label: 'ALPHA', sub: '2', value: '10', color: '#ff5a5f' },
      right: { label: 'BRAVO', sub: '1', value: '4', color: '#4ea8ff' }
    },
    vitals: { health: 73, armour: 12 },
    items: [{ id: 'bandage', key: '4', label: 'BANDAGE', count: 2 }],
    weapons: [{ key: '2', name: 'rifle', label: 'FUSIL', clip: 12, clipMax: 30, active: true }],
    killfeed: [{
      killer: 'TUEUR', killerTeam: 'A', victim: 'VICTIME', victimTeam: 'B',
      weaponLabel: 'Pistolet', involvesMe: true
    }],
    hits: [{ damage: 42, fatal: false }],
    medaille: { count: 2, victim: 'CIBLE', duration: 2600 },
    annonce: { title: 'ANNONCE', subtitle: 'DETAIL', duration: 3000 },
    notifs: [{ text: 'NOTIF', title: 'TITRE', level: 'info', duration: 5000, clovers: 0 }],
    classement: {
      title: 'CLASSEMENT', columns: ['JOUEUR', 'K'],
      rows: [{ cells: ['ALICE', '10'], color: '#ffd84d' }]
    }
  }, 854, 480);

  assert.ok(textes(ops).length > 10);
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('vue partielle ou bizarre : aucune exception et coordonnees bornees', () => {
  const vues = [
    { hud: null },
    { hud: {} },
    { hud: { title: 42, timer: 'x', badge: 7 } },
    { vitals: { health: NaN, armour: 'x' } },
    { items: [null, 42, {}] },
    { weapons: [null, {}, { key: '1', label: 'L', clip: Infinity, clipMax: NaN }] },
    { killfeed: [null, 42, {}] },
    { hits: [null, 42, {}, { damage: 'x', fatal: 'oui' }] },
    { medaille: {} },
    { medaille: { count: NaN, victim: 42 } },
    { annonce: {} },
    { notifs: [null, 42, {}] },
    { classement: { columns: null, rows: null } },
    { classement: { title: 42, columns: [42, null], rows: [null, { cells: [42, null], color: 'x' }] } }
  ];
  for (const vue of vues) {
    const { ctx, ops } = creerCtx();
    assert.doesNotThrow(() => Dessin.dessiner(ctx, vue, 854, 480));
    verifierCadre(ops, 854, 480);
    verifierEquilibre(ops);
  }
});

test('un texte trop large est coupe avec trois points', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    hud: { title: 'X'.repeat(200), subtitle: 'Y'.repeat(200) }
  }, 854, 480);
  const coupes = textes(ops).filter(t => t.endsWith('...'));
  assert.ok(coupes.length >= 1, 'au moins un texte coupe');
  verifierCadre(ops, 854, 480);
  verifierEquilibre(ops);
});

test('un ctx qui leve sur fillText laisse tout de meme restore', () => {
  const { ctx, ops } = creerCtx({ throwOn: 'fillText' });
  assert.throws(() => Dessin.dessiner(ctx, {
    hud: { title: 'TITRE' }
  }, 854, 480), /fillText/);
  assert.equal(compte(ops, 'save'), 1);
  assert.equal(compte(ops, 'restore'), 1);
  assert.equal(ops[ops.length - 1].op, 'restore');
});

test('petites dimensions : toutes les coordonnees restent dans le cadre', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    hud: { title: 'TITRE', timer: 5, left: { label: 'A', value: '1' } },
    vitals: { health: 50, armour: 50 },
    weapons: [{ key: '1', label: 'ARME', clip: 1, clipMax: 2, active: true }],
    hits: [{ damage: 3, fatal: false }],
    notifs: [{ text: 'N', title: 'T' }]
  }, 100, 100);
  verifierCadre(ops, 100, 100);
  verifierEquilibre(ops);

  const vide = creerCtx();
  assert.doesNotThrow(() => Dessin.dessiner(vide.ctx, { hud: { title: 'T' } }, 0, 0));
  assert.equal(vide.ops.length, 0);
});

/* --- Vrais textes des modes : rien d utile ne doit etre coupe ----------- */

const ATTAQUE = {
  title: 'Attaque de zone · Manche 3',
  subtitle: 'Vinewood  •  Combat  •  Premier à 5 manches gagnées  •  Chrono en pause',
  timer: 47, badge: { text: 'TU ATTAQUES · ÉLIMINÉ', color: '#ff5a5f' },
  left: { label: 'Équipe Rouge · Attaque', value: 2, sub: '3 / 5 en vie', color: '#ff5a5f' },
  right: { label: 'Équipe Bleue · Défense', value: 4, sub: '5 / 5 en vie', color: '#4ea8ff' }
};

test('attaque : manche, equipes, roles et chrono en pause sont ecrits en entier', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, { hud: ATTAQUE }, 854, 480);
  const ecrits = textes(ops);
  for (const attendu of ['Attaque de zone', 'Manche 3', '0:47', 'Équipe Rouge', 'Attaque',
    'Équipe Bleue', 'Défense', '3 / 5 en vie', 'TU ATTAQUES · ÉLIMINÉ', '2', '4']) {
    assert.ok(ecrits.includes(attendu), attendu + ' absent de ' + ecrits.join(' | '));
  }
  assert.ok(ecrits.join(' ').includes('Chrono en pause'));
  assert.ok(!ecrits.some(t => t.includes('...')), 'aucun texte coupe');
  verifierCadre(ops, 854, 480);
});

test('bandeau entier entre x=230 et x=624, libre pour l heure et le kill feed', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, { hud: ATTAQUE }, 854, 480);
  for (const o of ops.filter(x => x.op === 'fillRect')) {
    assert.ok(o.args[0] >= 230, 'debut ' + o.args[0]);
    assert.ok(o.args[0] + o.args[2] <= 624, 'fin ' + (o.args[0] + o.args[2]));
  }
});

test('kill feed : la victime reste entiere, l arme tombe la premiere', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    killfeed: [{ killer: 'Player12', victim: 'Player34', weaponLabel: 'Fusil à pompe d\'assaut' }]
  }, 854, 480);
  const ecrits = textes(ops);
  assert.ok(ecrits.includes('Player12'), ecrits.join('|'));
  assert.ok(ecrits.includes('Player34'), ecrits.join('|'));
});

test('kill feed : deux noms trop longs sont coupes tous les deux, ligne a droite de 624', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, { killfeed: [{ killer: 'T'.repeat(64), victim: 'V'.repeat(64) }] }, 854, 480);
  const ecrits = textes(ops);
  assert.ok(ecrits.some(t => /^T+\.\.\.$/.test(t)));
  assert.ok(ecrits.some(t => /^V+\.\.\.$/.test(t)));
  const fond = ops.find(o => o.op === 'fillRect');
  assert.ok(fond.args[0] >= 624 && fond.args[0] + fond.args[2] <= 854);
});

test('kill feed : premiere ligne mesuree avec sa police, sans HUD', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, { killfeed: [{ killer: 'A', victim: 'B' }, { killer: 'A', victim: 'B' }] }, 854, 480);
  const fonds = ops.filter(o => o.op === 'fillRect');
  assert.equal(fonds[0].args[0], fonds[1].args[0]);
  assert.ok(fonds[0].args[2] > 0);
});

test('degats nuls : aucun chiffre ; marqueur dessine a part', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, { hits: [{ damage: 0 }], marqueur: { fatal: true } }, 854, 480);
  assert.deepEqual(textes(ops), []);
  assert.equal(compte(ops, 'stroke'), 2);
});

test('trefles : motif et multiplicateur ; munitions : reserve infinie', () => {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, {
    notifs: [{ text: 'x', clovers: 50, reason: 'Élimination', mult: 2 }],
    weapons: [{ key: '1', label: 'Carabine', clip: 12, clipMax: 30, active: true }]
  }, 854, 480);
  assert.ok(textes(ops).includes('+50 trèfles · Élimination x2'));
  assert.ok(textes(ops).includes('1 Carabine 12 / ∞'));
});

/* --- 720p : 1280x720 vaut 1,5 fois 854x480, donc k = h / 480 vaut 1,5. --- */

/* Tous les elements du HUD, avec des donnees courtes : aucun texte n est coupe. */
const VUE_COMPLETE = {
  hud: {
    title: 'TITRE', subtitle: 'SOUS', timer: 42,
    badge: { text: 'BADGE', color: '#abcdef' },
    left: { label: 'ALPHA', sub: '2', value: '10', color: '#ff5a5f' },
    right: { label: 'BRAVO', sub: '1', value: '4', color: '#4ea8ff' }
  },
  vitals: { health: 73, armour: 12 },
  items: [{ id: 'bandage', key: '4', label: 'BANDAGE', count: 2 }],
  weapons: [{ key: '2', name: 'rifle', label: 'FUSIL', clip: 12, clipMax: 30, active: true }],
  killfeed: [{
    killer: 'TUEUR', killerTeam: 'A', victim: 'VICTIME', victimTeam: 'B',
    weaponLabel: 'Pistolet', involvesMe: true
  }],
  hits: [{ damage: 42, fatal: false }],
  marqueur: { fatal: true },
  medaille: { count: 2, victim: 'CIBLE', duration: 2600 },
  annonce: { title: 'ANNONCE', subtitle: 'DETAIL', duration: 3000 },
  notifs: [{ text: 'NOTIF', title: 'TITRE', level: 'info', duration: 5000, clovers: 0 }],
  classement: {
    title: 'CLASSEMENT', columns: ['JOUEUR', 'K'],
    rows: [{ cells: ['ALICE', '10'], color: '#ffd84d' }]
  }
};

function rendre(vue, largeur, hauteur) {
  const { ctx, ops } = creerCtx();
  Dessin.dessiner(ctx, vue, largeur, hauteur);
  return ops;
}

function taillePolice(op) {
  return parseFloat(/([0-9.]+)px/.exec(op.font)[1]);
}

/* Meme suite d operations a 854x480 et a 1280x720. Ordonnees, hauteurs et polices suivent k
   exactement. Les abscisses sont ancrees sur la largeur (854 ou 1280) : ecart d un pixel et demi
   au plus. Les largeurs de boites suivent aussi k, car le texte se mesure a la taille de police. */
function verifierAgrandissement(petit, grand) {
  assert.deepEqual(grand.map(o => o.op), petit.map(o => o.op), 'memes operations, meme ordre');
  petit.forEach((a, i) => {
    const b = grand[i];
    if (a.op === 'fillRect' || a.op === 'strokeRect') {
      assert.ok(Math.abs(b.args[0] - a.args[0] * 1.5) <= 1.5, i + ' x : ' + b.args[0]);
      assert.ok(Math.abs(b.args[1] - a.args[1] * 1.5) < 0.01, i + ' y : ' + b.args[1]);
      assert.ok(Math.abs(b.args[2] - a.args[2] * 1.5) < 0.01, i + ' largeur : ' + b.args[2]);
      assert.ok(Math.abs(b.args[3] - a.args[3] * 1.5) < 0.01, i + ' hauteur : ' + b.args[3]);
    } else if (a.op === 'fillText') {
      assert.ok(Math.abs(b.args[1] - a.args[1] * 1.5) <= 1.5, i + ' x : ' + b.args[1]);
      assert.ok(Math.abs(b.args[2] - a.args[2] * 1.5) < 0.01, i + ' y : ' + b.args[2]);
      assert.ok(Math.abs(taillePolice(b) - taillePolice(a) * 1.5) < 0.01, i + ' police : ' + b.font);
    } else if (a.op === 'moveTo' || a.op === 'lineTo') {
      assert.ok(Math.abs(b.args[0] - a.args[0] * 1.5) <= 1.5, i + ' x : ' + b.args[0]);
      assert.ok(Math.abs(b.args[1] - a.args[1] * 1.5) < 0.01, i + ' y : ' + b.args[1]);
    }
  });
}

test('720p : vue complete, memes operations que 854x480 a 1,5 fois', () => {
  const petit = rendre(VUE_COMPLETE, 854, 480);
  const grand = rendre(VUE_COMPLETE, 1280, 720);
  assert.ok(petit.length > 60, 'vue assez riche : ' + petit.length);
  verifierAgrandissement(petit, grand);
});

test('720p : vue complete tenue dans le cadre 1280x720, save/restore equilibres', () => {
  const ops = rendre(VUE_COMPLETE, 1280, 720);
  assert.ok(textes(ops).length > 10);
  verifierCadre(ops, 1280, 720);
  verifierEquilibre(ops);
});

test('720p : bandeau entre x=345 et x=936 (230 et 624 a 1,5 fois), tout dans le cadre', () => {
  const ops = rendre({ hud: ATTAQUE }, 1280, 720);
  for (const o of ops.filter(x => x.op === 'fillRect')) {
    assert.ok(o.args[0] >= 345 - 1.5, 'debut ' + o.args[0]);
    assert.ok(o.args[0] + o.args[2] <= 936 + 1.5, 'fin ' + (o.args[0] + o.args[2]));
  }
  verifierCadre(ops, 1280, 720);
});

test('720p : kill feed colle au bord droit a 7,5 px (5 px a 854), dans le cadre', () => {
  const petit = rendre({ killfeed: [{ killer: 'A', victim: 'B' }] }, 854, 480);
  const grand = rendre({ killfeed: [{ killer: 'A', victim: 'B' }] }, 1280, 720);
  const fondPetit = petit.find(o => o.op === 'fillRect');
  const fondGrand = grand.find(o => o.op === 'fillRect');
  const droitPetit = fondPetit.args[0] + fondPetit.args[2];
  const droitGrand = fondGrand.args[0] + fondGrand.args[2];
  assert.ok(Math.abs(droitPetit - (854 - 5)) < 1e-9, 'bord 854 : ' + droitPetit);
  assert.ok(Math.abs(droitGrand - (1280 - 7.5)) < 1e-9, 'bord 1280 : ' + droitGrand);
  verifierCadre(grand, 1280, 720);
});

test('720p : polices a 1,5 fois (11 px devient 16,5 px, 20 px devient 30 px)', () => {
  const ops = rendre(VUE_COMPLETE, 1280, 720);
  const tailles = new Set(ops.filter(o => o.op === 'fillText').map(taillePolice));
  assert.ok(tailles.has(16.5), [...tailles].join(', '));
  assert.ok(tailles.has(30), [...tailles].join(', '));
});
