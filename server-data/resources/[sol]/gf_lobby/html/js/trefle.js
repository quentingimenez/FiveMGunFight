/* Logo du trèfle, le même que la carte « +N trèfles » du HUD (gf_ui) :
   quatre feuilles vertes séparées par un liseré sombre, dans une pastille
   carrée. Remplace l'emoji, rendu différemment selon le poste.
   GfTrefle.icon() renvoie un <span class="trefle-logo"> ; la taille se règle
   en CSS (economy.css). ES5 : la page NUI du lobby n'est pas transpilée. */
(function () {
  'use strict';

  var NS = 'http://www.w3.org/2000/svg';
  var FEUILLE = 'M24 24C18.5 19.5 13 14.5 15.5 9.5 17.6 5.4 22.4 5.8 24 9.4 25.6 5.8 30.4 5.4 32.5 9.5 35 14.5 29.5 19.5 24 24z';

  function trace(d, cls, angle) {
    var p = document.createElementNS(NS, 'path');
    p.setAttribute('d', d);
    if (cls) p.setAttribute('class', cls);
    if (angle) p.setAttribute('transform', 'rotate(' + angle + ' 24 24)');
    return p;
  }

  function icon() {
    var box = document.createElement('span');
    box.className = 'trefle-logo';
    box.setAttribute('aria-hidden', 'true');
    var svg = document.createElementNS(NS, 'svg');
    svg.setAttribute('viewBox', '0 0 48 48');
    svg.appendChild(trace('M25 25c3 5 6.5 9.5 12 13.5', 'trefle-tige'));
    [45, 135, 225, 315].forEach(function (angle) {
      svg.appendChild(trace(FEUILLE, null, angle));
      svg.appendChild(trace('M24 22.5V11', 'trefle-nervure', angle));
    });
    box.appendChild(svg);
    return box;
  }

  window.GfTrefle = { icon: icon };
})();
