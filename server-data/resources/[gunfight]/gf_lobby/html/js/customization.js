/* Onglets du haut du lobby. INVENTAIRE et LEADERBOARD ouvrent les écrans de
   hub.js ; CAISSES, BOUTIQUE et PASS DE COMBAT la modale « bientôt disponible ».
   Le personnage s'édite depuis Inventaire > Personnage (Creator.openEdit).
   ES5 strict, chargé après app.js. */
(function () {
  'use strict';

  var Lobby = window.Lobby;
  if (!Lobby || typeof Lobby.el !== 'function') return;

  var el = Lobby.el;
  var icon = Lobby.icon;

  var TABS = [
    {
      id: 'inventory',
      label: 'INVENTAIRE',
      icon: 'weapon',
      ariaLabel: 'Inventaire : armes, voitures et personnage',
      action: 'hub',
      hub: 'inventory'
    },
    {
      id: 'crates',
      label: 'CAISSES',
      icon: 'spark',
      ariaLabel: 'Caisses : armes à gagner avec tes trèfles',
      action: 'hub',
      hub: 'crates'
    },
    {
      id: 'shop',
      label: 'BOUTIQUE',
      icon: 'crown',
      ariaLabel: 'Boutique — bientôt disponible',
      title: 'Boutique',
      description: 'Bientôt, des packs d’armes exclusifs achetables avec des coins, disponibles sur la boutique Tebex du serveur.',
      art: 'weapon',
      detail: 'COINS · PACKS EXCLUSIFS'
    },
    {
      id: 'pass',
      label: 'PASS DE COMBAT',
      icon: 'target',
      ariaLabel: 'Pass de combat — bientôt disponible',
      title: 'Pass de combat',
      description: 'Bientôt, 75 paliers à débloquer grâce à des quêtes qui changent chaque jour, avec une version gratuite et une version premium plus généreuse.',
      art: 'weapon',
      detail: '75 PALIERS · QUÊTES DU JOUR · GRATUIT / PREMIUM'
    },
    {
      id: 'leaderboard',
      label: 'LEADERBOARD',
      icon: 'users',
      ariaLabel: 'Classement des joueurs par victoires en attaque de zone',
      action: 'hub',
      hub: 'leaderboard'
    }
  ];

  var byId = {};
  var modal = null;
  var dialog = null;
  var closeButton = null;
  var backdrop = null;
  var lastTrigger = null;
  var titleNode = null;
  var descNode = null;
  var eyebrowNode = null;
  var artNode = null;
  var detailNode = null;

  function $(selector, root) {
    return (root || document).querySelector(selector);
  }

  function makeArt(kind) {
    var host = el('div', 'cust-art');
    host.setAttribute('aria-hidden', 'true');
    if (kind === 'character') {
      host.appendChild(el('div', 'cust-art-character'));
    } else {
      host.appendChild(el('div', 'cust-art-weapon'));
    }
    host.appendChild(el('div', 'cust-art-scan'));
    return host;
  }

  function buildModal() {
    if (modal) return;

    var host = $('#lobby-chrome') || document.body;

    backdrop = el('div', 'cust-backdrop');
    dialog = el('div', 'cust-dialog');
    dialog.setAttribute('role', 'dialog');
    dialog.setAttribute('aria-modal', 'true');
    dialog.setAttribute('aria-labelledby', 'cust-dialog-title');
    dialog.setAttribute('aria-describedby', 'cust-dialog-desc');
    dialog.classList.add('hidden');

    var head = el('div', 'cust-dialog-head');
    eyebrowNode = el('p', 'eyebrow cust-eyebrow', 'BIENTÔT DISPONIBLE');
    head.appendChild(eyebrowNode);
    closeButton = el('button', 'icon-btn cust-close');
    closeButton.type = 'button';
    closeButton.setAttribute('aria-label', 'Fermer la fenêtre');
    closeButton.appendChild(icon('close'));
    head.appendChild(closeButton);
    dialog.appendChild(head);

    var body = el('div', 'cust-dialog-body');
    titleNode = el('h2', 'cust-title', '');
    titleNode.id = 'cust-dialog-title';
    descNode = el('p', 'cust-desc', '');
    descNode.id = 'cust-dialog-desc';
    body.appendChild(titleNode);
    body.appendChild(descNode);
    dialog.appendChild(body);

    artNode = el('div', 'cust-art-wrap');
    dialog.appendChild(artNode);

    detailNode = el('p', 'cust-detail', '');
    dialog.appendChild(detailNode);

    var foot = el('div', 'cust-dialog-foot');
    var ok = el('button', 'btn primary cust-ok', 'Compris');
    ok.type = 'button';
    ok.appendChild(icon('check', 'cust-ok-icon'));
    foot.appendChild(ok);
    dialog.appendChild(foot);

    backdrop.appendChild(dialog);
    backdrop.classList.add('hidden');
    host.appendChild(backdrop);

    modal = backdrop;

    closeButton.addEventListener('click', closeModal);
    ok.addEventListener('click', closeModal);
    backdrop.addEventListener('mousedown', function (event) {
      if (event.target === backdrop) closeModal();
    });
    backdrop.addEventListener('touchstart', function (event) {
      if (event.target === backdrop) closeModal();
    }, { passive: true });
    dialog.addEventListener('keydown', trapTab);
    document.addEventListener('keydown', onKeyDown);
  }

  function focusables() {
    if (!dialog) return [];
    var nodes = dialog.querySelectorAll('button:not([disabled]), [href], input:not([disabled]), [tabindex]:not([tabindex="-1"])');
    var list = [];
    for (var i = 0; i < nodes.length; i += 1) {
      if (nodes[i].getAttribute('aria-hidden') !== 'true') list.push(nodes[i]);
    }
    return list;
  }

  function trapTab(event) {
    if (event.key !== 'Tab') return;
    var list = focusables();
    if (!list.length) return;
    var first = list[0];
    var last = list[list.length - 1];
    if (event.shiftKey && document.activeElement === first) {
      event.preventDefault();
      last.focus();
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault();
      first.focus();
    }
  }

  function onKeyDown(event) {
    if (!modal || modal.classList.contains('hidden')) return;
    if (event.key === 'Escape') {
      event.preventDefault();
      closeModal();
    } else if (event.key === 'Tab') {
      trapTab(event);
    }
  }

  function openModal(tab, trigger) {
    buildModal();
    if (!modal) return;
    lastTrigger = trigger || null;

    eyebrowNode.textContent = 'BIENTÔT DISPONIBLE';
    titleNode.textContent = tab.title;
    descNode.textContent = tab.description;
    detailNode.textContent = tab.detail;
    dialog.setAttribute('aria-labelledby', 'cust-dialog-title');
    dialog.setAttribute('aria-describedby', 'cust-dialog-desc');

    while (artNode.firstChild) artNode.removeChild(artNode.firstChild);
    artNode.appendChild(makeArt(tab.art));

    modal.classList.remove('hidden');
    dialog.classList.remove('hidden');
    closeButton.focus();
  }

  function closeModal() {
    if (!modal || modal.classList.contains('hidden')) return;
    modal.classList.add('hidden');
    dialog.classList.add('hidden');
    var trigger = lastTrigger;
    lastTrigger = null;
    if (trigger && trigger.focus && document.contains(trigger)) trigger.focus();
  }

  function makeTab(config) {
    var button = el('button', 'cust-tab');
    button.type = 'button';
    button.setAttribute('aria-label', config.ariaLabel);
    if (config.id === 'crates' && window.GfTrefle) {
      var trefle = window.GfTrefle.icon(); // logo du trèfle, comme le solde et les caisses
      trefle.classList.add('cust-tab-icon');
      button.appendChild(trefle);
    } else {
      button.appendChild(icon(config.icon, 'cust-tab-icon'));
    }
    button.appendChild(el('span', 'cust-tab-label', config.label));

    if (config.action === 'hub') {
      button.classList.add('cust-tab-live');
      button.setAttribute('data-hub', config.hub);
      button.addEventListener('click', function () {
        if (window.Hub && typeof window.Hub.open === 'function') window.Hub.open(config.hub);
      });
      return button;
    }

    if (config.action === 'creator') {
      button.classList.add('cust-tab-live');
      button.addEventListener('click', function () {
        if (window.Creator && typeof window.Creator.openEdit === 'function') {
          window.Creator.openEdit();
        }
      });
      return button;
    }

    button.setAttribute('aria-haspopup', 'dialog');
    var lock = icon('lock', 'cust-tab-lock');
    lock.setAttribute('aria-hidden', 'true');
    button.appendChild(lock);
    button.addEventListener('click', function () {
      openModal(config, button);
    });
    return button;
  }

  function mount() {
    var nav = $('#main-nav');
    if (!nav) return;
    if (nav.childElementCount > 0) return;

    for (var i = 0; i < TABS.length; i += 1) {
      var config = TABS[i];
      var button = makeTab(config);
      byId[config.id] = button;
      nav.appendChild(button);
    }
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', mount);
  } else {
    mount();
  }

  window.Customization = {
    open: function (id) {
      if (id === 'character') {
        if (window.Creator && typeof window.Creator.openEdit === 'function') {
          window.Creator.openEdit();
        }
        return;
      }
      var config = null;
      for (var i = 0; i < TABS.length; i += 1) {
        if (TABS[i].id === id) config = TABS[i];
      }
      if (config) openModal(config, byId[id]);
    },
    close: closeModal
  };
})();
