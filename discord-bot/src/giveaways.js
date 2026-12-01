'use strict';
// Giveaways : lancement, participation par bouton, fin automatique, reroll.

const { MessageFlags } = require('discord.js');
const G = require('./lib/giveaway');
const duree = require('./lib/duree');
const embeds = require('./lib/embeds');

const GARDE_MS = 30 * 86_400_000; // un giveaway terminé est oublié après 30 jours

function liste(etat) {
  etat.donnees.giveaways = etat.donnees.giveaways || [];
  return etat.donnees.giveaways;
}

async function lancer(interaction, etat, reglages, journal) {
  const ms = duree.lire(interaction.options.getString('duree', true));
  if (!ms) {
    return interaction.reply({ content: 'Durée invalide : 30m, 2h, 1j, 1h30m… (10 s à 30 jours).', flags: MessageFlags.Ephemeral });
  }
  const salon = interaction.options.getChannel('salon') || interaction.channel;
  let g;
  try {
    g = G.creer({
      id: 'en-attente',
      salonId: salon.id,
      hoteId: interaction.user.id,
      prix: interaction.options.getString('prix', true),
      gagnants: interaction.options.getInteger('gagnants') || 1,
      finA: Date.now() + ms,
    });
  } catch (e) {
    return interaction.reply({ content: `Giveaway refusé : ${e.message}.`, flags: MessageFlags.Ephemeral });
  }
  const message = await salon.send(embeds.giveaway(g, reglages));
  g.id = message.id;
  liste(etat).push(g);
  etat.sauver();
  journal(`giveaway « ${g.prix} » lancé par ${interaction.user.tag} pour ${duree.afficher(ms)}`);
  return interaction.reply({ content: `🎉 Giveaway lancé dans <#${salon.id}> pour ${duree.afficher(ms)}.`, flags: MessageFlags.Ephemeral });
}

async function participer(interaction, etat, reglages) {
  const g = liste(etat).find((x) => x.id === interaction.message.id);
  if (!g) return interaction.reply({ content: 'Ce giveaway n\'existe plus.', flags: MessageFlags.Ephemeral });
  const inscrit = G.basculer(g, interaction.user.id);
  if (inscrit === null) return interaction.reply({ content: 'Ce giveaway est terminé.', flags: MessageFlags.Ephemeral });
  etat.sauver();
  await interaction.update(embeds.giveaway(g, reglages));
  return interaction.followUp({
    content: inscrit ? '🎉 Tu participes au giveaway, bonne chance !' : 'Tu ne participes plus à ce giveaway.',
    flags: MessageFlags.Ephemeral,
  });
}

async function annoncer(client, g, reglages, texte, mentions = g.gagnantsTires) {
  const salon = await client.channels.fetch(g.salonId).catch(() => null);
  if (!salon) return;
  const message = await salon.messages.fetch(g.id).catch(() => null);
  if (message) await message.edit(embeds.giveaway(g, reglages)).catch(() => {});
  await salon.send({
    content: texte,
    allowedMentions: { users: mentions },
    ...(message ? { reply: { messageReference: message.id, failIfNotExists: false } } : {}),
  }).catch(() => {});
}

async function finir(client, g, etat, reglages, journal) {
  g.fini = true;
  g.finA = Math.min(g.finA, Date.now());
  g.gagnantsTires = G.tirer(g.participants, g.gagnants);
  etat.sauver();
  journal(`giveaway « ${g.prix} » terminé : ${g.gagnantsTires.length} gagnant(s) sur ${g.participants.length}`);
  await annoncer(client, g, reglages, g.gagnantsTires.length
    ? `🎉 Félicitations ${g.gagnantsTires.map((id) => `<@${id}>`).join(', ')} ! Vous gagnez **${g.prix}**. Ouvrez un ticket pour récupérer votre lot.`
    : `Le giveaway **${g.prix}** est terminé sans participant.`);
}

async function terminer(interaction, etat, reglages, journal) {
  const g = liste(etat).find((x) => x.id === interaction.options.getString('message', true).trim());
  if (!g || g.fini) return interaction.reply({ content: 'Giveaway introuvable ou déjà terminé.', flags: MessageFlags.Ephemeral });
  await interaction.deferReply({ flags: MessageFlags.Ephemeral });
  await finir(interaction.client, g, etat, reglages, journal);
  return interaction.editReply('Giveaway terminé.');
}

async function reroll(interaction, etat, reglages, journal) {
  const g = liste(etat).find((x) => x.id === interaction.options.getString('message', true).trim());
  if (!g || !g.fini) return interaction.reply({ content: 'Giveaway introuvable ou encore en cours.', flags: MessageFlags.Ephemeral });
  const restants = g.participants.filter((id) => !g.gagnantsTires.includes(id));
  const nouveaux = G.tirer(restants, interaction.options.getInteger('gagnants') || 1);
  if (!nouveaux.length) return interaction.reply({ content: 'Plus aucun participant à tirer.', flags: MessageFlags.Ephemeral });
  g.gagnantsTires = [...g.gagnantsTires, ...nouveaux];
  etat.sauver();
  journal(`reroll du giveaway « ${g.prix} » par ${interaction.user.tag}`);
  await interaction.reply({ content: 'Nouveau tirage effectué.', flags: MessageFlags.Ephemeral });
  // L'embed liste tous les gagnants (anciens et nouveaux), l'annonce ne cite que les nouveaux.
  return annoncer(interaction.client, g, reglages,
    `🔁 Nouveau tirage : ${nouveaux.map((id) => `<@${id}>`).join(', ')} gagne(nt) **${g.prix}** !`, nouveaux);
}

function surveiller(client, etat, reglages, journal) {
  const verifier = async () => {
    const maintenant = Date.now();
    for (const g of G.echus(liste(etat), maintenant)) {
      await finir(client, g, etat, reglages, journal).catch((e) => journal(`fin du giveaway impossible : ${e.message}`));
    }
    const avant = liste(etat).length;
    etat.donnees.giveaways = liste(etat).filter((g) => !g.fini || maintenant - g.finA < GARDE_MS);
    if (etat.donnees.giveaways.length !== avant) etat.sauver();
  };
  const proteger = () => verifier().catch((e) => journal(`suivi des giveaways : ${e.message}`));
  proteger();
  return setInterval(proteger, 10_000);
}

module.exports = { lancer, participer, terminer, reroll, surveiller };
