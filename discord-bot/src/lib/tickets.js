'use strict';
// Tickets : catégories, nom du salon, sujet (propriétaire, catégorie, numéro).

const CATEGORIES = [
  {
    id: 'support', label: 'Support', emoji: '🛠️',
    description: 'Un problème en jeu, une question, un bug.',
    accueil: 'Explique ton problème : ce que tu faisais, ce qui s\'est passé, et une capture si tu peux.',
  },
  {
    id: 'signalement', label: 'Signalement joueur', emoji: '🚨',
    description: 'Triche, comportement toxique, abus.',
    accueil: 'Donne le pseudo ou l\'ID du joueur, la date et l\'heure, et tes preuves (clip, captures).',
  },
  {
    id: 'remboursement', label: 'Remboursement', emoji: '💰',
    description: 'Arme, trèfles ou objet perdu.',
    accueil: 'Indique ce que tu as perdu, quand, et dans quelles circonstances.',
  },
  {
    id: 'candidature', label: 'Candidature staff', emoji: '📝',
    description: 'Rejoindre l\'équipe de modération.',
    accueil: 'Présente-toi : âge, disponibilités, expérience de modération, et pourquoi toi.',
  },
];

const PREFIXE_SUJET = 'gf-ticket';
const SNOWFLAKE = /^\d{17,20}$/;

function categorie(id) {
  return CATEGORIES.find((c) => c.id === id) || null;
}

function nomSalon(numero, pseudo) {
  const propre = String(pseudo || '')
    .normalize('NFD').replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 80) || 'joueur';
  return `ticket-${String(numero).padStart(4, '0')}-${propre}`.slice(0, 100);
}

function sujet({ proprietaire, categorie: cat, numero }) {
  return `${PREFIXE_SUJET}|${proprietaire}|${cat}|${numero}`;
}

function lireSujet(texte) {
  if (typeof texte !== 'string') return null;
  const [prefixe, proprietaire, cat, numero] = texte.split('|');
  if (prefixe !== PREFIXE_SUJET || !SNOWFLAKE.test(proprietaire || '') || !categorie(cat)) return null;
  const n = Number(numero);
  if (!Number.isInteger(n) || n < 1) return null;
  return { proprietaire, categorie: cat, numero: n };
}

module.exports = { CATEGORIES, categorie, nomSalon, sujet, lireSujet };
