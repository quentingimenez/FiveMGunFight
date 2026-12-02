# Discord : bot et accès au serveur

Deux pièces, un seul jeton de bot :

| Pièce | Où | Rôle |
|---|---|---|
| Bot Discord | `discord-bot/` (Node.js, discord.js 14), service Compose `discord-bot` | message de bienvenue, tickets avec transcript, giveaways |
| `gf_discord` | ressource FiveM | refuse la connexion à qui n'est pas membre du serveur Discord |
| `gf_lobby` | ressource FiveM (`cfx_serveur.lua`) | photo Discord du joueur affichée en premier dans le lobby |

Décision : [ADR 0008](adr/0008-bot-discord.md).

## 1. Créer le bot (une seule fois)

1. <https://discord.com/developers/applications> > **New Application**, nom
   « Gunfight ».
2. Onglet **Bot** : **Reset Token**, copier le jeton (c'est un secret : jamais
   dans Git, jamais dans un message).
3. Toujours dans **Bot**, section *Privileged Gateway Intents*, activer :
   - **Server Members Intent** (arrivées : message de bienvenue) ;
   - **Message Content Intent** (texte des messages dans les transcripts).
4. Onglet **OAuth2 > URL Generator** : scopes `bot` et `applications.commands`,
   permissions *Manage Channels*, *Manage Roles*, *View Channels*,
   *Send Messages*, *Embed Links*, *Attach Files*, *Read Message History*,
   *Manage Messages*. Ouvrir l'URL et inviter le bot sur le serveur.
5. Sur Discord, **rôle du bot au-dessus** du rôle d'arrivée (sinon il ne peut
   pas le donner).

## 2. Configuration

Activer le *mode développeur* de Discord (Paramètres > Avancés), puis clic
droit > **Copier l'identifiant** sur chaque élément.

| Variable (`.env`) | Obligatoire | Contenu |
|---|---|---|
| `DISCORD_BOT_TOKEN` | oui | jeton du bot (production : fichier `secrets/discord_bot_token`) |
| `DISCORD_GUILD_ID` | oui | identifiant du serveur Discord |
| `DISCORD_WELCOME_CHANNEL_ID` | bot | salon des messages de bienvenue |
| `DISCORD_TICKET_CATEGORY_ID` | bot | catégorie où les salons de tickets sont créés |
| `DISCORD_TICKET_LOG_CHANNEL_ID` | bot | salon staff qui reçoit chaque transcript |
| `DISCORD_STAFF_ROLE_ID` | bot | rôle qui voit et gère les tickets |
| `DISCORD_WELCOME_ROLE_ID` | non | rôle donné à chaque arrivée |
| `DISCORD_RULES_CHANNEL_ID` | non | salon du règlement cité par la bienvenue |
| `DISCORD_MEMBER_ROLE_ID` | non | rôle donné par la coche ✅ du règlement (jamais à l'arrivée) |
| `DISCORD_INVITE` | non | `https://discord.gg/…`, montré au joueur refusé en jeu |
| `FIVEM_CONNECT_URL` | non | `cfx.re/join/…`, bouton « Rejoindre le serveur » de la bienvenue |
| `DISCORD_COLOR` | non | couleur des messages, `#3DFF57` (vert trèfle) par défaut |
| `DISCORD_REQUIRED` | non | `false` coupe le contrôle d'accès en jeu (défaut `true`) |
| `COMPOSE_PROFILES` | — | `discord` pour démarrer le conteneur du bot avec le reste |

Il manque une valeur obligatoire : le bot s'arrête au démarrage et liste ce
qui manque dans ses journaux.

## 3. Démarrage

```powershell
docker compose -f docker-compose.yml -f docker-compose.dev.yml --profile discord up -d --build discord-bot
```

```powershell
docker compose -f docker-compose.yml -f docker-compose.dev.yml logs -f discord-bot
```

Attendu : « connecté en tant que … » puis « 8 commandes enregistrées sur … ».
L'état (numéro du dernier ticket, giveaways en cours) est gardé dans le volume
`discordbot` (`gunfight-prod-discordbot` en production).

Production : créer `secrets/discord_bot_token` (même vide) **avant** le
`up`, sinon Compose refuse de démarrer (voir
[`docker/secrets.exemple/README.md`](../docker/secrets.exemple/README.md)).
La préproduction (`docker-compose.staging.yml`) ne reçoit pas le jeton : le
contrôle d'accès et la photo Discord y restent coupés, volontairement.
En développement, le conteneur du bot se construit depuis `discord-bot/`. La
CI publie son image (`ghcr.io/quentingimenez/fivemgunfight-discord-bot`, job
`bot` de `docker.yml`) : la production la tire sans rien construire
(`DISCORD_BOT_IMAGE_REF` pour épingler un digest).

**Serveur Unraid** : le gérant ajoute le bot lui-même avec le gabarit
`deploy/unraid/Gunfight-DiscordBot.xml`, sans le dépôt. Pas à pas, volet jeu
compris : [runbook Unraid, section « Bot Discord »](runbooks/deploiement-unraid.md#bot-discord).

## 4. Fonctions du bot

### Bienvenue

À chaque arrivée : embed dans le salon de bienvenue (mention, photo du membre,
lien vers le règlement, rappel « garde Discord ouvert pour jouer », compteur de
membres) et bouton **Rejoindre le serveur** si `FIVEM_CONNECT_URL` est rempli.
Rôle d'arrivée donné si configuré. `/bienvenue-test` envoie le message pour
soi-même, pour vérifier le rendu.

### Tickets

- `/tickets-panneau` (permission *Gérer le serveur*) publie le panneau dans le
  salon courant : un embed et un menu déroulant à quatre catégories (Support,
  Signalement joueur, Remboursement, Candidature staff). Catégories et textes :
  `discord-bot/src/lib/tickets.js`.
- Choisir une catégorie crée `ticket-0042-pseudo` dans la catégorie Discord des
  tickets : seuls le joueur, le rôle staff et le bot le voient. Un seul ticket
  ouvert par joueur et par catégorie.
- Boutons du ticket : **Prendre en charge** (staff) et **Fermer** (auteur ou
  staff, avec confirmation).
- `/ticket ajouter @membre`, `/ticket retirer @membre`, `/ticket fermer`.
- À la fermeture : tous les messages (5 000 au plus) sont rendus en une page
  HTML autonome (`transcript-ticket-0042-pseudo.html`, texte échappé, seules les
  photos du CDN Discord gardées), envoyée **en message privé** à l'auteur du
  ticket et dans le salon de logs. MP fermés : le log le signale. Le salon est
  supprimé 5 s après.

### Modération

- `/tempmute membre:<@…> duree:<10m|2h|1j> [raison]` : exclusion temporaire
  Discord (28 jours au plus), réservée à la permission *Exclure temporairement
  des membres* ; `/unmute membre:<@…>` l'annule.
- `/clear nombre:<1-100>` : supprime les derniers messages du salon, réservé
  aux **administrateurs**. Discord refuse la suppression groupée des messages
  de plus de 14 jours : le bot l'indique.
- Chaque action est journalisée dans le salon de logs.
- Le rôle du bot doit être **au-dessus** des rôles des membres à mute
  (Paramètres du serveur > Rôles, glisser « SOLPVP Bot »).

### Règlement

`/reglement-publier` (administrateurs) poste dans le salon courant un résumé
des Conditions d'utilisation et des Règles de la communauté de Discord, avec
les liens officiels, et ajoute la réaction ✅. Cocher donne le rôle **Membre**
(`DISCORD_MEMBER_ROLE_ID`), décocher le retire. Le rôle n'est jamais donné à
l'arrivée. L'identifiant du message est gardé dans l'état du bot : republier
le règlement remplace l'ancien message valide.

### Giveaways

- `/giveaway lancer prix:<texte> duree:<30m|2h|1j|1h30m> [gagnants:1-20] [salon]`
- bouton **Participer** : un clic inscrit, un second retire ; le compteur est
  sur le bouton ;
- fin automatique (contrôle toutes les 10 s, survit à un redémarrage du bot) :
  tirage sans doublon, embed mis à jour, annonce des gagnants ;
- `/giveaway terminer message:<id>` et `/giveaway reroll message:<id>
  [gagnants]` (nouveaux gagnants pris parmi les non-gagnants).

## 5. Accès au serveur FiveM (`gf_discord`)

À la connexion, `gf_discord` lit l'identifiant `discord:` du joueur (FiveM le
fournit quand l'application Discord tourne sur le PC) et interroge
`GET /guilds/{serveur}/members/{id}` avec le jeton du bot.

| Cas | Résultat |
|---|---|
| Discord non lié à FiveM | refus : « ouvre Discord, puis relance FiveM », lien d'invitation |
| membre (HTTP 200) | accepté, mémorisé 5 min |
| pas membre (HTTP 404) | refus avec le lien d'invitation |
| Discord en panne, jeton refusé, pas de réponse en 8 s | **accepté**, ligne au journal |
| admin (`gunfight.admin`) | toujours accepté |
| jeton ou serveur non configuré, ou `DISCORD_REQUIRED=false` | contrôle coupé (dev, CI) |

Le refus en cas de panne serait plus strict, mais fermerait le serveur à tout
le monde à chaque incident Discord : le choix est dans l'ADR 0008.
Règles : `gf_discord/acces.lua`, testées par `tests/lua/discord_acces_test.lua`.

## 6. Photo Discord dans le lobby

Avec un jeton configuré, la photo du joueur vient d'abord de Discord, puis du
forum Cfx.re, puis de Steam : [`lobby.md`](lobby.md) § Profil Cfx.re.
