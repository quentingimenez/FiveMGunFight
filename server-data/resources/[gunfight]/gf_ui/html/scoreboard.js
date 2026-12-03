// =============================================================================
//  gf_ui - classement (touche Z, fin de partie). Caché, rien n'est dessiné : on
//  garde le dernier tableau reçu. Visible, les lignes sont mises à jour sur
//  place au lieu d'être refaites. Chargé avant app.js ; testé par
//  tests/js/scoreboard.test.js.
//  Le texte (noms des joueurs) est toujours posé par textContent.
// =============================================================================
const ScoreboardView = (() => {
    // Garde exactement `count` enfants de ce type, sans toucher à ceux qui restent.
    function resize(parent, count, tag) {
        while (parent.children.length > count) parent.lastChild.remove();
        while (parent.children.length < count) parent.appendChild(document.createElement(tag));
    }

    function setText(node, value) {
        const text = value === undefined || value === null ? '' : String(value);
        if (node.textContent !== text) node.textContent = text;
    }

    function drawRows(parent, rows, tag) {
        resize(parent, rows.length, 'tr');
        rows.forEach((row, i) => {
            const tr = parent.children[i];
            const cells = row.cells || [];
            resize(tr, cells.length, tag);
            cells.forEach((value, j) => setText(tr.children[j], value));
            if (tr.firstChild) tr.firstChild.style.borderLeftColor = row.color || '';
        });
    }

    function draw(root, d) {
        const rows = (d && d.rows) || [];
        setText(root.querySelector('.sb-title'), (d && d.title) ?? 'Classement');
        root.querySelector('.sb-empty').classList.toggle('hidden', rows.length > 0);
        drawRows(root.querySelector('thead'), d ? [{ cells: d.columns }] : [], 'th');
        drawRows(root.querySelector('tbody'), rows, 'td');
    }

    function create(root) {
        let data = null;
        let visible = false;
        let stale = false; // un tableau reçu n'est pas encore dessiné

        function refresh() {
            if (!visible || !stale) return;
            stale = false;
            draw(root, data);
        }

        return {
            set(d) {
                data = d;
                stale = true;
                refresh();
            },
            show(on) {
                visible = on;
                refresh();
                root.classList.toggle('hidden', !on);
            },
        };
    }

    return { create };
})();
