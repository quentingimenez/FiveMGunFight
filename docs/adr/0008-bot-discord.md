# ADR 0008 — Bot Discord et accès réservé aux membres du serveur Discord

- **Statut** : accepté
- **Date** : 2026-12-01
- **Décideurs** : Warden696

## Contexte

Le serveur veut un bot Discord (bienvenue, tickets avec transcript en message
privé, giveaways), la photo Discord du joueur en jeu, et que seuls les membres
du serveur Discord puissent rejoindre le serveur FiveM.

Le lobby savait déjà afficher une photo Discord, mais en dernier recours
(après Cfx.re et Steam), et la convar `gf_discord_bot_token` n'était posée par
rien. Aucune ressource ne filtrait les connexions.

## Options

1. **Bot hors du dépôt** (projet et hébergement séparés) : rien à changer ici,
   mais deux configurations à tenir et un jeton dupliqué.
2. **Bot dans le dépôt, en Node.js (discord.js)**, service Compose à côté de
   `fxserver`, même `.env`, même jeton que le serveur de jeu. Node.js est déjà
   dans l'image de vérification : les modules purs du bot sont testés par
   `node --test` comme les pages NUI.
3. **Bot en Lua dans FXServer** : pas de passerelle Discord (WebSocket) côté
   FXServer ; écarté.

Pour l'accès : refuser **aussi** quand Discord est injoignable (strict) ou
laisser entrer (souple).

## Décision

- Option 2 : `discord-bot/`, service `discord-bot` du profil Compose
  `discord`, démarré seulement quand il est configuré.
- Accès au jeu réservé aux **membres du serveur Discord** (pas de rôle exigé),
  par la ressource `gf_discord` ; admins exemptés.
- En cas de panne de Discord (5xx, 429, jeton refusé, pas de réponse en 8 s),
  le joueur **entre** et la panne est journalisée : une panne extérieure ne doit
  pas fermer le serveur.
- Sans jeton ou sans serveur configurés, tout est coupé : le développement et
  la CI ne changent pas.
- Photo du lobby : **Discord en premier**, puis Cfx.re, puis Steam.
- Tickets ouverts par un menu déroulant (quatre catégories), transcript HTML en
  MP et dans un salon de logs.

## Conséquences

- Les joueurs doivent lancer l'application Discord avant FiveM.
- Production : un nouveau secret `discord_bot_token` (fichier pouvant être
  vide) doit exister avant la mise à jour.
- Deux intents privilégiés (membres, contenu des messages) à activer sur le
  portail développeur.
- L'image du bot n'est pas publiée par la CI : elle se construit depuis
  `discord-bot/`. Publication sur GHCR et suivi Dependabot de `npm` : chantier
  C26 (fichiers `.github/`, PR dédiée).

## Références

- [`docs/discord.md`](../discord.md)
- `server-data/resources/[gunfight]/gf_discord/`, `discord-bot/`
- Tests : `tests/lua/discord_acces_test.lua`, `tests/js/discord_bot.test.js`
