/* Coins de la boutique (monnaie d'échange des packs) :
   pastille en haut à droite, après celle des trèfles (clic : Boutique).
   Le solde part du serveur : hub.lua le relaie dans chaque message
   « hubBoutique » (ouverture, don admin) et « hubBoutiqueResult »
   (réponse d'achat — il voyage toujours, même en cas de refus).
   ES5 strict, après trefle.js. */
(function () {
  'use strict';

  var NS = 'http://www.w3.org/2000/svg';
  var FACE = 'M24 5 40 14.2v19.6L24 43 8 33.8V14.2Z';
  var COEUR = 'M24 13.5 33.5 19v10L24 34.5 14.5 29V19Z';

  function trace(d, cls) {
    var p = document.createElementNS(NS, 'path');
    p.setAttribute('d', d);
    p.setAttribute('class', cls);
    return p;
  }

  function icon() {
    var box = document.createElement('span');
    box.className = 'coin-logo';
    box.setAttribute('aria-hidden', 'true');
    var svg = document.createElementNS(NS, 'svg');
    svg.setAttribute('viewBox', '0 0 48 48');
    svg.appendChild(trace(FACE, 'coin-face'));
    svg.appendChild(trace(COEUR, 'coin-coeur'));
    box.appendChild(svg);
    return box;
  }

  function nombre(n) {
    var s = String(Math.max(0, Math.floor(Number(n) || 0)));
    return s.replace(/\B(?=(\d{3})+(?!\d))/g, ' ');
  }

  var Lobby = window.Lobby;
  if (!Lobby || typeof Lobby.el !== 'function') {
    window.GfCoin = { icon: icon };
    return;
  }
  var el = Lobby.el;

  var pill = null;
  var balance = null;
  var dernierSolde = null; // dernier solde reçu : affiché au montage si la pastille tarde

  function maj(valeur) {
    if (typeof valeur !== 'number' || !isFinite(valeur)) return;
    dernierSolde = valeur;
    if (balance) balance.textContent = nombre(valeur);
  }

  /* economy.js monte la pastille des trèfles au même événement
     « DOMContentLoaded » : on attend le groupe d'icônes et, si elle tarde,
     la pastille des trèfles pour se placer à sa droite. La pastille COINS
     ne dépend pas d'elle (esquisse : même montage que les trèfles). */
  function mountPill(sansTrefle) {
    if (pill) return;
    var group = document.querySelector('.hub-topicons');
    if (!group) return;
    var trefle = group.querySelector('.trefle-pill');
    if (!trefle && !sansTrefle) return;
    pill = el('button', 'coin-pill');
    pill.type = 'button';
    pill.title = 'Coins : à dépenser dans la boutique — en v1, crédités par l\'équipe du serveur';
    pill.setAttribute('aria-label', 'Coins');
    pill.appendChild(icon());
    balance = el('span', 'coin-balance', dernierSolde === null ? '—' : nombre(dernierSolde));
    pill.appendChild(balance);
    pill.addEventListener('click', function () {
      if (window.Hub && typeof window.Hub.open === 'function') window.Hub.open('boutique');
    });
    if (trefle) group.insertBefore(pill, trefle.nextSibling);
    else group.insertBefore(pill, group.firstChild);
  }

  function demarrer() {
    var essais = 0;
    var minuteur = window.setInterval(function () {
      essais += 1;
      // Filet : après 15 s sans pastille de trèfles, on s'affiche quand même.
      mountPill(essais > 60);
      if (pill || essais > 60) window.clearInterval(minuteur);
    }, 250);
    // Solde dès l'arrivée au lobby : le serveur répond « hubBoutique »,
    // la pastille se met à jour même la boutique fermée.
    Lobby.send('hubBoutique');
  }

  Lobby.on('hubBoutique', function (payload) {
    if (!payload || typeof payload !== 'object') return;
    maj(payload.balance);
  });

  Lobby.on('hubBoutiqueResult', function (payload) {
    if (!payload || typeof payload !== 'object') return;
    maj(payload.balance);
  });

  window.GfCoin = {
    icon: icon,
    maj: maj,
    format: nombre,
  };

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', demarrer);
  else demarrer();
})();
