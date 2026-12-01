'use strict';
// Commandes slash, au format JSON de l'API Discord, enregistrées sur le
// serveur Discord au démarrage. Permissions par défaut (bitfield) :
// ManageGuild = 0x20, ManageMessages = 0x2000.

const GERER_SERVEUR = String(0x20);
const GERER_MESSAGES = String(0x2000);
const ADMINISTRATEUR = String(0x8);
const EXCLURE_TEMPORAIREMENT = String(1n << 40n);  // Moderate Members

const DEFINITIONS = [
  {
    name: 'tickets-panneau',
    description: 'Publie le panneau d\'ouverture de tickets dans ce salon',
    default_member_permissions: GERER_SERVEUR,
    dm_permission: false,
  },
  {
    name: 'ticket',
    description: 'Gérer le ticket de ce salon',
    default_member_permissions: GERER_MESSAGES,
    dm_permission: false,
    options: [
      {
        type: 1, name: 'ajouter', description: 'Ajoute un membre à ce ticket',
        options: [{ type: 6, name: 'membre', description: 'Membre à ajouter', required: true }],
      },
      {
        type: 1, name: 'retirer', description: 'Retire un membre de ce ticket',
        options: [{ type: 6, name: 'membre', description: 'Membre à retirer', required: true }],
      },
      { type: 1, name: 'fermer', description: 'Ferme ce ticket et envoie le transcript' },
    ],
  },
  {
    name: 'giveaway',
    description: 'Gérer les giveaways',
    default_member_permissions: GERER_SERVEUR,
    dm_permission: false,
    options: [
      {
        type: 1, name: 'lancer', description: 'Lance un giveaway',
        options: [
          { type: 3, name: 'prix', description: 'Ce qui est à gagner', required: true, max_length: 200 },
          { type: 3, name: 'duree', description: 'Durée : 30m, 2h, 1j, 1h30m…', required: true },
          { type: 4, name: 'gagnants', description: 'Nombre de gagnants (1 par défaut)', min_value: 1, max_value: 20 },
          { type: 7, name: 'salon', description: 'Salon du giveaway (celui-ci par défaut)', channel_types: [0, 5] },
        ],
      },
      {
        type: 1, name: 'terminer', description: 'Termine un giveaway maintenant',
        options: [{ type: 3, name: 'message', description: 'ID du message du giveaway', required: true }],
      },
      {
        type: 1, name: 'reroll', description: 'Retire au sort de nouveaux gagnants',
        options: [
          { type: 3, name: 'message', description: 'ID du message du giveaway', required: true },
          { type: 4, name: 'gagnants', description: 'Nombre de gagnants à tirer (1 par défaut)', min_value: 1, max_value: 20 },
        ],
      },
    ],
  },
  {
    name: 'tempmute',
    description: 'Rend un membre muet pour une durée (exclusion temporaire Discord)',
    default_member_permissions: EXCLURE_TEMPORAIREMENT,
    dm_permission: false,
    options: [
      { type: 6, name: 'membre', description: 'Membre à rendre muet', required: true },
      { type: 3, name: 'duree', description: 'Durée : 10m, 2h, 1j… (28 jours au plus)', required: true },
      { type: 3, name: 'raison', description: 'Raison (journalisée)', max_length: 400 },
    ],
  },
  {
    name: 'unmute',
    description: 'Rend la parole à un membre mute',
    default_member_permissions: EXCLURE_TEMPORAIREMENT,
    dm_permission: false,
    options: [{ type: 6, name: 'membre', description: 'Membre à unmute', required: true }],
  },
  {
    name: 'clear',
    description: 'Supprime les derniers messages de ce salon',
    default_member_permissions: ADMINISTRATEUR,
    dm_permission: false,
    options: [{ type: 4, name: 'nombre', description: 'Nombre de messages (1 à 100)', required: true, min_value: 1, max_value: 100 }],
  },
  {
    name: 'reglement-publier',
    description: 'Publie le règlement dans ce salon, avec la coche qui donne le rôle Membre',
    default_member_permissions: ADMINISTRATEUR,
    dm_permission: false,
  },
  {
    name: 'bienvenue-test',
    description: 'Envoie le message de bienvenue pour toi, pour vérifier son rendu',
    default_member_permissions: GERER_SERVEUR,
    dm_permission: false,
  },
];

module.exports = { DEFINITIONS };
