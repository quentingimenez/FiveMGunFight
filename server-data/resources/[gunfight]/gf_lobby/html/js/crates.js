/* Onglet CAISSES du lobby : caisses payées en trèfles, armes à gagner.
   Vue enregistrée dans hub.js (Hub.register). Données : gf_stats/trefles.lua
   via hub.lua (hubCrates : { crates, photos } ; hubCrateResult : { crate,
   weapon, duplicate, refund, failed }). Le tirage est fait par le serveur :
   la bande défilante ne fait que montrer le résultat déjà décidé.
   ES5 strict, après economy.js. */
(function () {
  'use strict';

  var Lobby = window.Lobby;
  if (!Lobby || typeof Lobby.el !== 'function' || !window.Hub) return;
  var el = Lobby.el;
  var TREFLE = '🍀';
  var RARETES = {
    commun: 'Commun', rare: 'Rare', epique: 'Épique', legendaire: 'Légendaire',
  };
  var BANDE = 42;      // cartes dans la bande
  var GAGNANTE = 36;   // place de l'arme gagnée dans la bande
  var DUREE_MS = 4800; // défilement

  var body = null;
  var caisses = null;
  var photos = {};
  var enCours = null; // id de la caisse en cours d'ouverture

  function format(n) {
    return window.Trefles ? window.Trefles.format(n) : String(n);
  }

  function solde() {
    return window.Trefles ? window.Trefles.balance() : null;
  }

  function visible() {
    return body && window.Hub.current() === 'crates';
  }

  function photo(arme, className) {
    var box = el('div', className);
    if (arme && photos[arme.name]) {
      var img = el('img');
      img.src = photos[arme.name];
      img.alt = '';
      box.appendChild(img);
    } else {
      box.appendChild(el('span', 'crate-noimg', 'ARME'));
    }
    return box;
  }

  function prix(n) {
    var p = el('span', 'crate-price');
    p.appendChild(el('span', 'trefle-emoji', TREFLE));
    p.appendChild(el('span', null, format(n)));
    return p;
  }

  function carte(caisse) {
    var card = el('article', 'crate-card crate-' + caisse.id);
    var head = el('header', 'crate-head');
    head.appendChild(el('h3', 'crate-name', caisse.label));
    head.appendChild(prix(caisse.price));
    card.appendChild(head);
    if (caisse.description) card.appendChild(el('p', 'crate-desc', caisse.description));
    var liste = el('ul', 'crate-loot');
    (caisse.weapons || []).forEach(function (arme) {
      var li = el('li', 'crate-item rarity-' + arme.rarity);
      li.appendChild(photo(arme, 'crate-item-photo'));
      var txt = el('div', 'crate-item-text');
      txt.appendChild(el('strong', null, arme.label));
      txt.appendChild(el('span', null, (RARETES[arme.rarity] || '') + ' · ' + String(arme.chance).replace('.', ',') + ' %'));
      li.appendChild(txt);
      liste.appendChild(li);
    });
    card.appendChild(liste);
    var manque = solde() !== null && solde() < caisse.price;
    var b = el('button', 'crate-open', enCours === caisse.id ? 'OUVERTURE…' : manque ? 'TRÈFLES INSUFFISANTS' : 'OUVRIR');
    b.type = 'button';
    b.disabled = !!enCours || manque;
    b.addEventListener('click', function () {
      if (enCours) return;
      enCours = caisse.id;
      Lobby.send('hubOpenCrate', { id: caisse.id });
      rendre();
    });
    card.appendChild(b);
    return card;
  }

  function rendre() {
    if (!visible()) return;
    body.replaceChildren();
    var head = el('div', 'crates-head');
    head.appendChild(el('p', 'crates-intro', 'Ouvre une caisse avec tes trèfles pour gagner une arme. ' +
      'Une arme déjà possédée te rend la moitié du prix.'));
    var s = el('div', 'crates-balance');
    s.appendChild(el('span', null, 'SOLDE'));
    s.appendChild(prix(solde() === null ? 0 : solde()));
    head.appendChild(s);
    body.appendChild(head);
    if (!caisses) {
      body.appendChild(el('p', 'hub-empty', 'Chargement des caisses…'));
      return;
    }
    var grille = el('div', 'crates-grid');
    caisses.forEach(function (c) { grille.appendChild(carte(c)); });
    body.appendChild(grille);
  }

  // Bande défilante : armes au hasard selon les chances, l'arme gagnée à sa place.
  function tirage(caisse) {
    var armes = caisse.weapons || [];
    var total = 0;
    armes.forEach(function (a) { total += Number(a.chance) || 1; });
    var r = Math.random() * total;
    for (var i = 0; i < armes.length; i += 1) {
      r -= Number(armes[i].chance) || 1;
      if (r < 0) return armes[i];
    }
    return armes[armes.length - 1];
  }

  function ouverture(resultat) {
    var caisse = null;
    (caisses || []).forEach(function (c) { if (c.id === resultat.crate) caisse = c; });
    if (!caisse || !visible()) { enCours = null; rendre(); return; }
    body.replaceChildren();
    var scene = el('div', 'crate-reveal');
    scene.appendChild(el('h3', 'crate-reveal-title', caisse.label));
    var fenetre = el('div', 'crate-window');
    var bande = el('div', 'crate-strip');
    for (var i = 0; i < BANDE; i += 1) {
      var arme = i === GAGNANTE ? resultat.weapon : tirage(caisse);
      var tuile = el('div', 'crate-tile rarity-' + (arme && arme.rarity));
      tuile.appendChild(photo(arme, 'crate-tile-photo'));
      tuile.appendChild(el('span', 'crate-tile-name', arme ? arme.label : ''));
      bande.appendChild(tuile);
    }
    fenetre.appendChild(bande);
    fenetre.appendChild(el('div', 'crate-marker'));
    scene.appendChild(fenetre);
    var bilan = el('div', 'crate-result hidden');
    scene.appendChild(bilan);
    body.appendChild(scene);

    // Position finale : centre de la tuile gagnante sous le repère, avec un
    // léger décalage aléatoire pour que l'arrêt ne tombe pas toujours au milieu.
    // Minuterie plutôt que requestAnimationFrame : elle part même si la page
    // n'a pas encore été peinte, et la mise en page est lue juste avant.
    window.setTimeout(function () {
      var tuileGagnante = bande.children[GAGNANTE];
      var largeur = tuileGagnante.offsetWidth;
      var cible = tuileGagnante.offsetLeft + largeur / 2 - fenetre.clientWidth / 2;
      cible += (Math.random() - 0.5) * largeur * 0.6;
      bande.style.transition = 'transform ' + DUREE_MS + 'ms cubic-bezier(0.12, 0.7, 0.15, 1)';
      bande.style.transform = 'translateX(' + (-cible) + 'px)';
    }, 30);
    window.setTimeout(function () {
      if (!scene.isConnected) { enCours = null; return; }
      bande.children[GAGNANTE].classList.add('is-won');
      bilan.classList.remove('hidden');
      bilan.appendChild(el('span', 'crate-result-label rarity-' + resultat.weapon.rarity,
        (RARETES[resultat.weapon.rarity] || '').toUpperCase()));
      bilan.appendChild(el('strong', 'crate-result-name', resultat.weapon.label));
      var detail = resultat.failed
        ? 'L’arme n’a pas pu être ajoutée : tes ' + format(resultat.refund) + ' trèfles sont rendus.'
        : resultat.duplicate
          ? 'Déjà dans ton casier : ' + format(resultat.refund) + ' ' + TREFLE + ' rendus.'
          : 'Ajoutée à ton casier, avec tous ses coloris.';
      bilan.appendChild(el('p', 'crate-result-detail', detail));
      var ok = el('button', 'crate-open', 'CONTINUER');
      ok.type = 'button';
      ok.addEventListener('click', function () { rendre(); });
      bilan.appendChild(ok);
      enCours = null;
    }, DUREE_MS + 150);
  }

  window.Hub.register('crates', 'CAISSES', function (node) {
    body = node;
    rendre();
    Lobby.send('hubCrates');
    Lobby.send('hubEconomy');
  });

  Lobby.on('hubCrates', function (payload) {
    if (!payload || !Array.isArray(payload.crates)) return;
    caisses = payload.crates;
    if (payload.photos) Object.keys(payload.photos).forEach(function (k) { photos[k] = payload.photos[k]; });
    if (!enCours) rendre();
  });

  Lobby.on('hubCrateResult', function (payload) {
    if (!payload || !payload.weapon) { enCours = null; rendre(); return; }
    ouverture(payload);
  });

  Lobby.on('hubEconomy', function () { if (!enCours) rendre(); });

  Lobby.on('hubError', function () {
    if (!enCours) return;
    enCours = null;
    rendre();
  });
})();
