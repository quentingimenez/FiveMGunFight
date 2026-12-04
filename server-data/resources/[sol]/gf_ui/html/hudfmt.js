// =============================================================================
//  gf_ui - mise en forme pure du HUD (sans DOM), testée par
//  tests/js/hud_format.test.js. Chargé avant app.js.
// =============================================================================
const HudFmt = (() => {
    const MAX_CLOVERS = 1000000;
    const MAX_REASON = 80;

    // 1250 -> "+1 250" (espace fine insécable entre les milliers)
    function formatClovers(n) {
        return '+' + String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ' ');
    }

    // Notification de trèfles : { clovers, reason | text, mult } -> { amount, reason, mult }
    // ou null. Le motif reste du texte brut (affiché par textContent).
    function clovers(d) {
        if (!d || typeof d !== 'object') return null;
        const n = d.clovers;
        if (!Number.isInteger(n) || n < 1 || n > MAX_CLOVERS) return null;
        const raw = typeof d.reason === 'string' ? d.reason : d.text;
        const reason = typeof raw === 'string' ? raw.slice(0, MAX_REASON) : '';
        const m = d.mult;
        const mult = typeof m === 'number' && isFinite(m) && m > 1
            ? String(Math.round(m * 100) / 100).replace('.', ',') : null;
        return { amount: n, reason, mult };
    }

    // Préférences d'affichage (gf_ui/prefs.lua) -> classes à poser sur <body>.
    // Seul le booléen false masque : une donnée absente ou illisible n'enlève rien.
    function classesPrefs(prefs) {
        const p = prefs && typeof prefs === 'object' ? prefs : {};
        return {
            'sans-marqueur': p.hitmarker === false,
            'sans-killfeed': p.killfeed === false,
        };
    }

    return { formatClovers, clovers, classesPrefs };
})();

// Tests node : sans effet dans le jeu.
if (typeof module === 'object' && module.exports) module.exports = HudFmt;
