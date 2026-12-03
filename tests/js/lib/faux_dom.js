'use strict';
// Faux DOM minimal pour tester les scripts du lobby (gf_lobby/html/js) sous Node.
// Seules les méthodes utilisées par ces scripts sont couvertes. Le texte passe
// par textContent, comme dans un navigateur : rien n'est interprété comme du HTML.
const fs = require('node:fs');
const vm = require('node:vm');

class Noeud {
  constructor(balise, classes, texte) {
    this.balise = balise;
    this.enfants = [];
    this.parentNode = null;
    this.ecouteurs = {};
    this.attributs = {};
    this.className = classes || '';
    this.disabled = false;
    this.texteSeul = texte == null ? '' : String(texte);
    // Style en ligne minimal (setProperty, getPropertyValue) : les variables CSS
    // comme --niveau passent par là, comme dans le navigateur.
    this.proprietes = {};
    this.style = {
      setProperty: (nom, valeur) => { this.proprietes[nom] = String(valeur); },
      getPropertyValue: (nom) => this.proprietes[nom] || '',
    };
  }

  get textContent() {
    return this.texteSeul + this.enfants.map((e) => e.textContent).join('');
  }

  set textContent(valeur) {
    this.replaceChildren();
    this.texteSeul = String(valeur);
  }

  get firstChild() {
    return this.enfants[0] || null;
  }

  get nextSibling() {
    const parent = this.parentNode;
    if (!parent) return null;
    return parent.enfants[parent.enfants.indexOf(this) + 1] || null;
  }

  get classList() {
    const noeud = this;
    return {
      add(classe) {
        const liste = noeud.className.split(' ').filter(Boolean);
        if (!liste.includes(classe)) liste.push(classe);
        noeud.className = liste.join(' ');
      },
      contains(classe) {
        return noeud.className.split(' ').includes(classe);
      },
    };
  }

  appendChild(enfant) {
    return this.insertBefore(enfant, null);
  }

  insertBefore(enfant, reference) {
    if (enfant.parentNode) enfant.parentNode.retirer(enfant);
    enfant.parentNode = this;
    if (reference == null) this.enfants.push(enfant);
    else this.enfants.splice(this.enfants.indexOf(reference), 0, enfant);
    return enfant;
  }

  retirer(enfant) {
    this.enfants = this.enfants.filter((e) => e !== enfant);
    enfant.parentNode = null;
  }

  replaceChildren() {
    this.enfants.forEach((e) => { e.parentNode = null; });
    this.enfants = [];
  }

  setAttribute(nom, valeur) {
    this.attributs[nom] = String(valeur);
  }

  addEventListener(type, fn) {
    (this.ecouteurs[type] = this.ecouteurs[type] || []).push(fn);
  }

  // Clic utilisateur : un bouton désactivé ne reçoit pas le clic, comme le navigateur.
  click() {
    if (this.disabled) return;
    (this.ecouteurs.click || []).forEach((fn) => fn({ type: 'click' }));
  }

  querySelector(selecteur) {
    return chercher(this, selecteur)[0] || null;
  }
}

// Descendants, en profondeur, portant la classe donnée (sélecteur « .classe »).
function chercher(racine, selecteur) {
  const classe = selecteur.replace(/^\./, '');
  const trouves = [];
  const parcourir = (noeud) => {
    noeud.enfants.forEach((enfant) => {
      if (enfant.className.split(' ').includes(classe)) trouves.push(enfant);
      parcourir(enfant);
    });
  };
  parcourir(racine);
  return trouves;
}

function creerDocument(corps) {
  return {
    readyState: 'complete',
    createElement: (balise) => new Noeud(balise, ''),
    createElementNS: (_ns, balise) => new Noeud(balise, ''),
    querySelector: (selecteur) => (corps ? chercher(corps, selecteur)[0] || null : null),
    addEventListener: () => {},
  };
}

// Lobby : el (même forme que app.js), envois, toasts et abonnements simulés.
function creerLobby() {
  const ecoutes = {};
  const lobby = {
    envois: [],
    toasts: [],
    el: (balise, classes, texte) => new Noeud(balise, classes || '', texte),
    icon: (nom) => new Noeud('span', 'icon ' + (nom || '')),
    on(nom, fn) {
      (ecoutes[nom] = ecoutes[nom] || []).push(fn);
    },
    send(nom, charge) {
      lobby.envois.push({ nom, charge });
    },
    toast(message, type) {
      lobby.toasts.push({ message, type });
    },
    emettre(nom, charge) {
      (ecoutes[nom] || []).forEach((fn) => fn(charge));
    },
  };
  return lobby;
}

// Exécute un script navigateur dans un contexte isolé. `globaux` fournit window,
// document, etc. ; le même objet est renvoyé, complété par ce que le script expose.
function charger(chemin, globaux) {
  const contexte = vm.createContext(globaux);
  vm.runInContext(fs.readFileSync(chemin, 'utf8'), contexte, { filename: chemin });
  return contexte;
}

module.exports = { Noeud, chercher, creerDocument, creerLobby, charger };
