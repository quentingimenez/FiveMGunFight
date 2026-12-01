'use strict';
// Règles de modération : durée d'un tempmute (exclusion temporaire Discord),
// nombre de messages d'un /clear, validation du règlement par la coche.

const duree = require('./duree');

const MUTE_MAX = 28 * 86_400_000;   // limite de l'exclusion temporaire Discord
const CLEAR_MAX = 100;              // limite d'une suppression groupée Discord
const COCHE = '✅';

function dureeMute(texte) {
  const ms = duree.lire(texte);
  return ms && ms <= MUTE_MAX ? ms : null;
}

function nombreClear(n) {
  return Number.isInteger(n) && n >= 1 && n <= CLEAR_MAX ? n : null;
}

function valideReglement(etat, messageId, emoji) {
  return Boolean(etat && etat.reglementMessage) && etat.reglementMessage === messageId && emoji === COCHE;
}

module.exports = { dureeMute, nombreClear, valideReglement, COCHE, MUTE_MAX, CLEAR_MAX };
