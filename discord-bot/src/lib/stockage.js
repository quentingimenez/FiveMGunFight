'use strict';
// État persistant du bot (numéro de ticket, giveaways) dans un fichier JSON.
// Écriture atomique : fichier temporaire puis renommage.

const fs = require('node:fs');
const path = require('node:path');

function lire(fichier, defaut) {
  try {
    return JSON.parse(fs.readFileSync(fichier, 'utf8'));
  } catch {
    return structuredClone(defaut);
  }
}

function ecrire(fichier, valeur) {
  fs.mkdirSync(path.dirname(fichier), { recursive: true });
  const temporaire = `${fichier}.${process.pid}.tmp`;
  fs.writeFileSync(temporaire, JSON.stringify(valeur, null, 2));
  fs.renameSync(temporaire, fichier);
}

module.exports = { lire, ecrire };
