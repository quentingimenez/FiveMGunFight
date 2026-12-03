# ADR 0016 — Redzone à 100 places

- **Statut** : accepté le 2026-12-02
- **Date** : 2026-12-02
- **Décideurs** : l'utilisateur (décision du 2 décembre 2026)

## Contexte

Un client FiveM a 128 places de joueurs, la sienne comprise : il voit au plus
127 autres joueurs proches (code public du serveur, `ServerGameState.cpp` ;
« proche » = moins de 424 m). Au-delà, un joueur n'est pas créé chez ce client :
on se fait tuer par quelqu'un d'invisible.

L'Attaque est limitée à 30 joueurs. La redzone n'avait aucune limite et met
tout le monde dans le même monde, sur une petite carte (audits du serveur,
constats PC-01 et PS-02). Calcul : à 200 joueurs, 72 invisibles pour chacun.

## Options

1. **Aucune limite** : des joueurs invisibles dès 129 en redzone.
2. **Plusieurs redzones de 100 places** : plus de monde en jeu, mais `S`, le
   HUD, le kill feed et le journal supposent une seule partie par mode. Gros
   chantier.
3. **Une seule redzone de 100 places** : simple et sûr ; les suivants attendent.

## Décision

L'option 3. Mots de l'utilisateur : 100 joueurs au plus en redzone, et c'est
tout ; le joueur 101 reste au lobby jusqu'à ce qu'une place se libère.

- **Réglage** : `Config.MaxPlayers = 100` dans `gf_redzone/config.lua`. La
  marge jusqu'à 127 couvre les admins spectateurs, qui sont dans ce monde sans
  prendre de place.
- **Un seul contrôle**, dans `gf_core` : le mode déclare `maxPlayers` à
  `RegisterMode`, et `setMode` refuse l'entrée. Toutes les entrées y passent
  (lobby, commande `redzone`, `setmode`). Le compte se fait sur la table des
  modes de `gf_core` : pas de compteur à part, donc pas de place perdue.
- **Escouade** : elle entre entière ou pas du tout (`CheckModePlaces`).
  Refusée, elle garde sa place dans la file d'Attaque.
- **Admin** : `setmode` vers une redzone pleine est refusé aussi. Dépasser la
  limite rendrait des joueurs invisibles pour tous les autres. L'admin libère
  d'abord une place (`setmode <autre joueur> lobby`).
- **Place gardée** : mourir, réapparaître, finir une partie ou relancer son
  client sans quitter le serveur ne fait pas perdre la place.
- **Place libérée** : retour au lobby, changement de mode, déconnexion. Une
  reconnexion ramène au lobby, sans place réservée.
- **Pas de file d'attente** : le joueur refusé retente quand il veut.

## Conséquences

- Plus de joueur invisible en redzone à cause du nombre de joueurs.
- Au-delà de 130 joueurs en jeu (100 + 30), les autres attendent au lobby.
- Baisser `MaxPlayers` ne fait sortir personne : les entrées sont refusées
  jusqu'à ce que le nombre redescende. (Redémarrer `gf_redzone` renvoie tout le
  monde au lobby, comme avant.)
- Plusieurs redzones demanderaient un nouvel ADR.

## Références

- `gf_core/modes.lua` (`refusPlaces`), `gf_core/server_modes.lua`,
  `gf_lobby/lancement.lua`
- `tests/lua/redzone_places_test.lua`, `tests/js/lobby_places.test.js`
