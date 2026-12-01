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

// Le bot est placé tout en haut : sans ce contrôle, un modérateur pourrait,
// par le bot, mute un membre plus haut que lui (un fondateur).
function peutModerer(auteur, cible) {
  return auteur.proprietaire === true || auteur.position > cible.position;
}

function valideReglement(etat, messageId, emoji) {
  return Boolean(etat && etat.reglementMessage) && etat.reglementMessage === messageId && emoji === COCHE;
}

module.exports = { dureeMute, nombreClear, peutModerer, valideReglement, COCHE, MUTE_MAX, CLEAR_MAX };
