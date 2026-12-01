'use strict';
// Durées des giveaways : « 30m », « 2h », « 1j », « 1h30m ». Bornes : 10 s à 30 jours.

const UNITES = { s: 1000, m: 60_000, h: 3_600_000, j: 86_400_000, d: 86_400_000 };
const MIN = 10_000;
const MAX = 30 * 86_400_000;

function lire(texte) {
  if (typeof texte !== 'string') return null;
  const propre = texte.toLowerCase().replace(/\s+/g, '');
  if (!/^(\d+[smhjd])+$/.test(propre)) return null;
  let total = 0;
  for (const [, n, unite] of propre.matchAll(/(\d+)([smhjd])/g)) {
    total += Number(n) * UNITES[unite];
  }
  return total >= MIN && total <= MAX ? total : null;
}

function afficher(ms) {
  const parties = [];
  let reste = Math.max(0, Math.round(ms / 1000));
  const j = Math.floor(reste / 86_400); reste -= j * 86_400;
  const h = Math.floor(reste / 3600); reste -= h * 3600;
  const m = Math.floor(reste / 60); reste -= m * 60;
  if (j) parties.push(`${j} j`);
  if (h) parties.push(`${h} h`);
  if (m) parties.push(`${m} min`);
  if (!parties.length) parties.push(`${reste} s`);
  return parties.join(' ');
}

module.exports = { lire, afficher, MIN, MAX };
