'use strict';
// Configuration lue dans l'environnement (docker-compose.yml, .env).
// Le jeton vient de DISCORD_BOT_TOKEN, ou du fichier DISCORD_BOT_TOKEN_FILE
// (secret Docker en production) : voir index.js.

const SNOWFLAKE = /^\d{17,20}$/;
const COULEUR_DEFAUT = 0x3dff57;   // vert trèfle du lobby (gf_lobby economy.css)

const OBLIGATOIRES = [
  ['DISCORD_GUILD_ID', 'guilde'],
  ['DISCORD_WELCOME_CHANNEL_ID', 'salonBienvenue'],
  ['DISCORD_TICKET_CATEGORY_ID', 'categorieTickets'],
  ['DISCORD_TICKET_LOG_CHANNEL_ID', 'salonLogs'],
  ['DISCORD_STAFF_ROLE_ID', 'roleStaff'],
];
const FACULTATIFS = [
  ['DISCORD_WELCOME_ROLE_ID', 'roleBienvenue'],
  ['DISCORD_RULES_CHANNEL_ID', 'salonRegles'],
  ['DISCORD_MEMBER_ROLE_ID', 'roleMembre'],
];

function couleur(texte) {
  const m = /^#?([0-9a-f]{6})$/i.exec(String(texte || '').trim());
  return m ? parseInt(m[1], 16) : COULEUR_DEFAUT;
}

function lire(env) {
  const erreurs = [];
  const reglages = {
    jeton: (env.DISCORD_BOT_TOKEN || '').trim(),
    couleur: couleur(env.DISCORD_COLOR),
    nomServeur: (env.SERVER_NAME || 'Gunfight').trim(),
    connexion: (env.FIVEM_CONNECT_URL || '').trim() || null,
    invitation: (env.DISCORD_INVITE || '').trim() || null,
  };
  if (!reglages.jeton) erreurs.push('DISCORD_BOT_TOKEN manquant');
  for (const [nom, cle] of OBLIGATOIRES) {
    const valeur = (env[nom] || '').trim();
    if (!SNOWFLAKE.test(valeur)) erreurs.push(`${nom} manquant ou invalide (identifiant Discord attendu)`);
    reglages[cle] = valeur;
  }
  for (const [nom, cle] of FACULTATIFS) {
    const valeur = (env[nom] || '').trim();
    if (valeur && !SNOWFLAKE.test(valeur)) erreurs.push(`${nom} invalide`);
    reglages[cle] = SNOWFLAKE.test(valeur) ? valeur : null;
  }
  return { reglages, erreurs };
}

module.exports = { lire };
