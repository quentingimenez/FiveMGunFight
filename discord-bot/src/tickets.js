'use strict';
// Tickets : ouverture par le menu du panneau, salon privé, prise en charge,
// fermeture avec transcript HTML envoyé en MP au joueur et au salon de logs.

const { ChannelType, PermissionFlagsBits: P, MessageFlags } = require('discord.js');
const T = require('./lib/tickets');
const embeds = require('./lib/embeds');
const transcript = require('./lib/transcript');

const MAX_MESSAGES = 5000;
// Verrous en mémoire : double clic ou double confirmation ne créent ni deux
// salons ni deux transcripts.
const ouvertures = new Set();   // 'utilisateur:catégorie'
const fermetures = new Set();   // id du salon

const DROITS_JOUEUR = [P.ViewChannel, P.SendMessages, P.ReadMessageHistory, P.AttachFiles, P.EmbedLinks];

function estStaff(membre, reglages) {
  return membre.roles.cache.has(reglages.roleStaff) || membre.permissions.has(P.ManageGuild);
}

function ticketDe(salon) {
  return salon && salon.type === ChannelType.GuildText ? T.lireSujet(salon.topic) : null;
}

async function ouvrir(interaction, etat, reglages, journal) {
  const categorie = T.categorie(interaction.values[0]);
  await interaction.deferReply({ flags: MessageFlags.Ephemeral });
  // Remet le menu à zéro pour qu'on puisse rechoisir la même catégorie.
  await interaction.message.edit(embeds.panneauTickets(reglages)).catch(() => {});
  if (!categorie) return interaction.editReply('Catégorie inconnue.');

  const verrou = `${interaction.user.id}:${categorie.id}`;
  if (ouvertures.has(verrou)) return interaction.editReply('Ton ticket est en cours de création…');
  ouvertures.add(verrou);
  try {
    return await creerTicket(interaction, categorie, etat, reglages, journal);
  } finally {
    ouvertures.delete(verrou);
  }
}

async function creerTicket(interaction, categorie, etat, reglages, journal) {
  const guilde = interaction.guild;
  const existant = guilde.channels.cache.find((s) => {
    const t = ticketDe(s);
    return t && t.proprietaire === interaction.user.id && t.categorie === categorie.id;
  });
  if (existant) return interaction.editReply(`Tu as déjà un ticket ouvert ici : <#${existant.id}>`);

  etat.donnees.compteur = (etat.donnees.compteur || 0) + 1;
  const numero = etat.donnees.compteur;
  etat.sauver();

  let salon;
  try {
    salon = await guilde.channels.create({
      name: T.nomSalon(numero, interaction.member.displayName),
      type: ChannelType.GuildText,
      parent: reglages.categorieTickets,
      topic: T.sujet({ proprietaire: interaction.user.id, categorie: categorie.id, numero }),
      permissionOverwrites: [
        { id: guilde.roles.everyone.id, deny: [P.ViewChannel] },
        { id: interaction.user.id, allow: DROITS_JOUEUR },
        { id: reglages.roleStaff, allow: [...DROITS_JOUEUR, P.ManageMessages] },
        { id: interaction.client.user.id, allow: [...DROITS_JOUEUR, P.ManageChannels, P.ManageMessages] },
      ],
    });
  } catch (e) {
    journal(`création du ticket impossible : ${e.message}`);
    return interaction.editReply('Impossible de créer le ticket. Préviens un membre du staff.');
  }
  await salon.send(embeds.accueilTicket({
    categorie, proprietaire: interaction.user.id, numero, staffRole: reglages.roleStaff, reglages,
  }));
  journal(`ticket #${numero} (${categorie.id}) ouvert par ${interaction.user.tag}`);
  return interaction.editReply(`Ton ticket est ouvert : <#${salon.id}>`);
}

async function prendre(interaction, reglages) {
  if (!estStaff(interaction.member, reglages)) {
    return interaction.reply({ content: 'Réservé au staff.', flags: MessageFlags.Ephemeral });
  }
  const composants = interaction.message.components.map((rangee) => ({
    type: 1,
    components: rangee.components.map((c) => ({
      ...c.toJSON(), ...(c.customId === 'ticket:prendre' ? { disabled: true, label: `Pris par ${interaction.member.displayName}`.slice(0, 80) } : {}),
    })),
  }));
  await interaction.update({ components: composants });
  return interaction.channel.send({
    embeds: [{ color: reglages.couleur, description: `🙋 Ticket pris en charge par <@${interaction.user.id}>.` }],
    allowedMentions: { parse: [] },
  });
}

async function demanderFermeture(interaction, reglages) {
  const t = ticketDe(interaction.channel);
  if (!t) return interaction.reply({ content: 'Ce salon n\'est pas un ticket.', flags: MessageFlags.Ephemeral });
  if (t.proprietaire !== interaction.user.id && !estStaff(interaction.member, reglages)) {
    return interaction.reply({ content: 'Seuls l\'auteur du ticket et le staff peuvent le fermer.', flags: MessageFlags.Ephemeral });
  }
  return interaction.reply(embeds.confirmerFermeture());
}

async function toutLire(salon) {
  const messages = [];
  let avant;
  while (messages.length < MAX_MESSAGES) {
    const lot = await salon.messages.fetch({ limit: 100, ...(avant ? { before: avant } : {}) });
    if (!lot.size) break;
    messages.push(...lot.values());
    avant = lot.last().id;
    if (lot.size < 100) break;
  }
  return messages.reverse();
}

async function fermer(interaction, reglages, journal) {
  const salon = interaction.channel;
  const t = ticketDe(salon);
  if (!t) return interaction.reply({ content: 'Ce salon n\'est pas un ticket.', flags: MessageFlags.Ephemeral });
  if (t.proprietaire !== interaction.user.id && !estStaff(interaction.member, reglages)) {
    return interaction.reply({ content: 'Seuls l\'auteur du ticket et le staff peuvent le fermer.', flags: MessageFlags.Ephemeral });
  }
  if (fermetures.has(salon.id)) {
    return interaction.reply({ content: 'Ce ticket est déjà en cours de fermeture.', flags: MessageFlags.Ephemeral });
  }
  fermetures.add(salon.id);
  try {
    await interaction.update({ content: '🔒 Fermeture du ticket, génération du transcript…', components: [] });
    await archiver(interaction, salon, t, reglages, journal);
  } catch (e) {
    fermetures.delete(salon.id);
    throw e;
  }
  return null;
}

async function annulerFermeture(interaction, reglages) {
  const t = ticketDe(interaction.channel);
  if (t && t.proprietaire !== interaction.user.id && !estStaff(interaction.member, reglages)) {
    return interaction.reply({ content: 'Seuls l\'auteur du ticket et le staff peuvent annuler.', flags: MessageFlags.Ephemeral });
  }
  await interaction.deferUpdate();
  return interaction.message.delete().catch(() => {});
}

async function archiver(interaction, salon, t, reglages, journal) {
  const categorie = T.categorie(t.categorie);
  const messages = await toutLire(salon);
  const proprietaire = await interaction.client.users.fetch(t.proprietaire).catch(() => null);
  const html = transcript.rendre({
    serveur: interaction.guild.name,
    salon: salon.name,
    categorie: categorie.label,
    proprietaire: proprietaire ? proprietaire.tag : t.proprietaire,
    fermePar: interaction.user.tag,
    ouvertLe: salon.createdAt,
    fermeLe: new Date(),
    messages: messages.map((m) => ({
      auteur: { nom: m.member?.displayName || m.author.username, avatar: m.author.displayAvatarURL({ extension: 'png', size: 64 }), bot: m.author.bot },
      contenu: m.content,
      date: m.createdAt,
      pieces: [...m.attachments.values()].map((a) => ({ nom: a.name, url: a.url })),
      embeds: m.embeds.map((e) => ({ titre: e.title || '', description: e.description || '' })),
    })),
  });
  const fichier = { attachment: Buffer.from(html, 'utf8'), name: `transcript-${salon.name}.html` };
  const resume = embeds.ticketFerme({
    categorie, salon: salon.name, numero: t.numero, fermePar: `<@${interaction.user.id}>`, messages: messages.length, reglages,
  });

  let mpEnvoye = false;
  if (proprietaire) {
    mpEnvoye = await proprietaire.send({ embeds: [resume], files: [fichier] }).then(() => true).catch(() => false);
  }
  const logs = await interaction.guild.channels.fetch(reglages.salonLogs).catch(() => null);
  if (logs && logs.isTextBased()) {
    await logs.send({
      content: `Ticket de <@${t.proprietaire}>${mpEnvoye ? '' : ' · ⚠️ MP impossible (messages privés fermés)'}`,
      allowedMentions: { parse: [] },
      embeds: [resume],
      files: [fichier],
    }).catch((e) => journal(`log du ticket impossible : ${e.message}`));
  }
  journal(`ticket #${t.numero} fermé par ${interaction.user.tag} (${messages.length} messages, MP ${mpEnvoye ? 'envoyé' : 'refusé'})`);
  await salon.send(`Transcript ${mpEnvoye ? 'envoyé en message privé' : 'non envoyé en MP (messages privés fermés), il reste au staff'}. Suppression du salon dans 5 secondes.`);
  setTimeout(() => {
    salon.delete(`Ticket fermé par ${interaction.user.tag}`).catch(() => {}).finally(() => fermetures.delete(salon.id));
  }, 5000);
}

async function commande(interaction, reglages, journal) {
  const sous = interaction.options.getSubcommand();
  const t = ticketDe(interaction.channel);
  if (!t) return interaction.reply({ content: 'À utiliser dans un salon de ticket.', flags: MessageFlags.Ephemeral });
  if (sous === 'fermer') return demanderFermeture(interaction, reglages);
  const membre = interaction.options.getUser('membre', true);
  if (sous === 'ajouter') {
    await interaction.channel.permissionOverwrites.edit(membre.id, {
      ViewChannel: true, SendMessages: true, ReadMessageHistory: true, AttachFiles: true, EmbedLinks: true,
    });
    journal(`${membre.tag} ajouté au ticket #${t.numero}`);
    return interaction.reply(`✅ <@${membre.id}> a été ajouté au ticket.`);
  }
  if (membre.id === t.proprietaire) {
    return interaction.reply({ content: 'Impossible de retirer l\'auteur du ticket.', flags: MessageFlags.Ephemeral });
  }
  await interaction.channel.permissionOverwrites.delete(membre.id);
  return interaction.reply(`➖ <@${membre.id}> a été retiré du ticket.`);
}

async function publierPanneau(interaction, reglages) {
  await interaction.channel.send(embeds.panneauTickets(reglages));
  return interaction.reply({ content: 'Panneau publié.', flags: MessageFlags.Ephemeral });
}

module.exports = { ouvrir, prendre, demanderFermeture, fermer, annulerFermeture, commande, publierPanneau };
