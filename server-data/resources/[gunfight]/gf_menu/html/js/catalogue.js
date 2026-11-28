/* Catalogue d'armes du casier et de /armes, au-dessus de la grille construite
   par app.js (une carte par arme, dans l'ordre de la liste) :
   - coloris : les armes d'une même famille (même modèle, couleurs différentes)
     partagent une carte ; une pastille de la couleur de chaque coloris le
     sélectionne. Données : data/coloris.json (scripts/coloris_armes.py) ;
   - recherche par nom et filtre par catégorie, gardés d'un affichage à l'autre ;
   - position de défilement gardée quand la grille est redessinée (prise d'une
     arme, équipement), au lieu de revenir en haut. */
(function () {
  'use strict';

  var data = {};
  var chosen = {};  // famille -> arme choisie
  var filters = {}; // écran (casier / armes) -> { text, category }
  var HEX = /^#[0-9a-f]{6}$/i;
  var ORDER = ['Fusil d\'assaut', 'Mitraillette', 'Fusil à pompe', 'Pistolet', 'Précision', 'Spéciale'];

  fetch('data/coloris.json')
    .then(function (response) { return response.json(); })
    .then(function (json) { if (json && typeof json === 'object') data = json; })
    .catch(function () {});

  function info(name) {
    var entry = typeof name === 'string' ? data[name] : null;
    return entry && typeof entry.famille === 'string' && HEX.test(entry.couleur) ? entry : null;
  }

  function norm(text) {
    return String(text || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');
  }

  function node(tag, className, text) {
    var element = document.createElement(tag);
    if (className) element.className = className;
    if (text !== undefined) element.textContent = text;
    return element;
  }

  // Groupes affichés : une famille de coloris = un groupe, une arme seule = un groupe.
  function buildGroups(grid, weapons) {
    var groups = [];
    var byFamily = {};
    Array.prototype.slice.call(grid.children).forEach(function (card, index) {
      var weapon = weapons[index] || {};
      var member = { card: card, name: weapon.name, label: weapon.label || weapon.name, category: weapon.category || 'Autre' };
      var entry = info(weapon.name);
      if (entry && byFamily[entry.famille]) {
        byFamily[entry.famille].members.push(member);
        return;
      }
      var group = { family: entry ? entry.famille : null, members: [member] };
      if (entry) byFamily[entry.famille] = group;
      groups.push(group);
    });
    groups.forEach(function (group) {
      var members = group.members;
      var names = members.map(function (m) { return m.name; });
      group.shown = members[names.indexOf(chosen[group.family])] ||
        members.find(function (m) { return m.card.querySelector('.is-equipped'); }) || members[0];
    });
    return groups;
  }

  function swatches(grid, group, member, refresh) {
    var row = node('div', 'weapon-swatches');
    group.members.forEach(function (other) {
      var dot = node('button', 'weapon-swatch' + (other === member ? ' is-active' : ''));
      dot.type = 'button';
      dot.style.backgroundColor = info(other.name).couleur;
      dot.title = other.label;
      dot.setAttribute('aria-label', 'Coloris ' + other.label);
      dot.addEventListener('click', function () {
        if (other === group.shown) return;
        chosen[group.family] = other.name;
        group.shown = other;
        refresh();
      });
      row.appendChild(dot);
    });
    member.card.insertBefore(row, member.card.querySelector('.weapon-actions'));
  }

  function toolbar(state, categories, refresh) {
    var bar = node('div', 'weapon-toolbar');
    var search = node('input', 'weapon-search');
    search.type = 'search';
    search.placeholder = 'Rechercher une arme…';
    search.value = state.text;
    search.addEventListener('input', function () { state.text = search.value; refresh(); });
    bar.appendChild(search);
    var chips = node('div', 'weapon-categories');
    [''].concat(categories.list).forEach(function (category) {
      var label = category || 'Toutes';
      var chip = node('button', 'weapon-category-chip', label + ' (' + categories.count[category] + ')');
      chip.type = 'button';
      chip.dataset.category = category;
      chip.addEventListener('click', function () { state.category = category; refresh(); });
      chips.appendChild(chip);
    });
    bar.appendChild(chips);
    return bar;
  }

  function enhance(grid, weapons) {
    if (!Array.isArray(weapons) || weapons.length !== grid.children.length) return grid;
    var screen = weapons.some(function (w) { return w && 'owned' in w; }) ? 'armes' : 'casier';
    var state = filters[screen] = filters[screen] || { text: '', category: '' };
    // Défilement de l'affichage précédent du même écran, à reprendre après le rendu.
    var previous = document.querySelector('.weapon-panel .weapon-browser');
    var scroll = previous && previous.dataset.screen === screen ? previous.closest('.weapon-panel').scrollTop : 0;

    var groups = buildGroups(grid, weapons);
    var categories = { list: [], count: { '': groups.length } };
    groups.forEach(function (group) {
      var category = group.members[0].category;
      if (!(category in categories.count)) { categories.count[category] = 0; categories.list.push(category); }
      categories.count[category] += 1;
    });
    if (!(state.category in categories.count)) state.category = '';
    categories.list.sort(function (a, b) {
      var ia = ORDER.indexOf(a), ib = ORDER.indexOf(b);
      return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib) || a.localeCompare(b);
    });

    var browser = node('div', 'weapon-browser');
    browser.dataset.screen = screen;
    var bar;
    function refresh() {
      var query = norm(state.text).trim();
      var empty = true;
      groups.forEach(function (group) {
        var inCategory = !state.category || group.members[0].category === state.category;
        var matches = group.members.filter(function (m) { return !query || norm(m.label).indexOf(query) >= 0; });
        // Une recherche sur un coloris (« gold ») affiche ce coloris de la famille.
        if (matches.length && matches.indexOf(group.shown) < 0 && query) group.shown = matches[0];
        var anchor = group.members[0].card;
        if (group.shown.card !== anchor && group.shown.card.nextSibling !== anchor) grid.insertBefore(group.shown.card, anchor);
        group.members.forEach(function (m) {
          m.card.hidden = !(m === group.shown && inCategory && matches.length);
          if (group.members.length > 1) {
            m.card.querySelectorAll('.weapon-swatch').forEach(function (dot, i) {
              dot.classList.toggle('is-active', group.members[i] === group.shown);
            });
          }
        });
        if (inCategory && matches.length) empty = false;
      });
      bar.querySelectorAll('.weapon-category-chip').forEach(function (chip) {
        chip.classList.toggle('is-active', chip.dataset.category === state.category);
      });
      emptyNote.hidden = !empty;
    }
    bar = toolbar(state, categories, refresh);
    var emptyNote = node('p', 'stage-text weapon-empty', 'Aucune arme ne correspond.');
    groups.forEach(function (group) {
      if (group.members.length > 1) group.members.forEach(function (m) { swatches(grid, group, m, refresh); });
    });
    browser.appendChild(bar);
    browser.appendChild(grid);
    browser.appendChild(emptyNote);
    refresh();
    if (scroll) {
      // Après l'insertion du panneau par app.js, avant l'affichage : pas de saut visible.
      Promise.resolve().then(function () {
        var panel = browser.closest('.weapon-panel');
        if (panel) panel.scrollTop = scroll;
      });
    }
    return browser;
  }

  window.GFCatalogue = { enhance: enhance };
})();
