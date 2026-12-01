'use strict';
// Transcript d'un ticket : une page HTML autonome, tout le texte échappé.
// Seules les images du CDN Discord sont gardées, seuls les liens https.

function echapper(texte) {
  return String(texte ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function urlCdn(url) {
  return typeof url === 'string' && /^https:\/\/(cdn|media)\.discordapp\.(com|net)\/[^\s"'<>]+$/.test(url)
    ? url : null;
}

function urlSure(url) {
  return typeof url === 'string' && /^https:\/\/[^\s"'<>]+$/.test(url) ? url : null;
}

function date(d) {
  return new Date(d).toISOString().replace('T', ' ').slice(0, 16) + ' UTC';
}

function message(m) {
  const avatar = urlCdn(m.auteur.avatar);
  const pieces = (m.pieces || [])
    .map((p) => {
      const url = urlSure(p.url);
      return url
        ? `<a class="piece" href="${echapper(url)}">📎 ${echapper(p.nom)}</a>`
        : `<span class="piece">📎 ${echapper(p.nom)}</span>`;
    })
    .join('');
  const embeds = (m.embeds || [])
    .map((e) => `<div class="embed"><b>${echapper(e.titre)}</b><div>${echapper(e.description)}</div></div>`)
    .join('');
  return `<div class="msg">
  ${avatar ? `<img class="av" src="${echapper(avatar)}" alt="">` : '<div class="av"></div>'}
  <div class="corps">
    <div class="tete"><span class="nom">${echapper(m.auteur.nom)}</span>${m.auteur.bot ? '<span class="bot">BOT</span>' : ''}<span class="date">${date(m.date)}</span></div>
    <div class="texte">${echapper(m.contenu)}</div>${embeds}${pieces}
  </div>
</div>`;
}

function rendre(t) {
  const messages = t.messages || [];
  return `<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${echapper(t.salon)} — transcript</title>
<style>
body{margin:0;background:#1e1f22;color:#dbdee1;font:15px/1.4 system-ui,sans-serif}
header{background:#2b2d31;padding:20px 24px;border-bottom:3px solid #e63946}
h1{margin:0 0 6px;font-size:20px;color:#fff}
.meta{color:#a5a8ad;font-size:13px}
main{padding:12px 24px;max-width:960px}
.msg{display:flex;gap:12px;padding:8px 0}
.av{width:40px;height:40px;border-radius:50%;background:#3f4147;flex:none}
.nom{font-weight:600;color:#fff}.date{color:#80848e;font-size:12px;margin-left:8px}
.bot{background:#5865f2;color:#fff;font-size:10px;padding:1px 4px;border-radius:3px;margin-left:6px}
.texte{white-space:pre-wrap;word-break:break-word}
.embed{border-left:4px solid #e63946;background:#2b2d31;padding:8px 12px;margin-top:4px;border-radius:4px;white-space:pre-wrap}
.piece{display:inline-block;margin-top:4px;color:#00a8fc}
</style></head><body>
<header><h1>${echapper(t.serveur)} · ${echapper(t.salon)}</h1>
<div class="meta">Catégorie : ${echapper(t.categorie)} · Ouvert par ${echapper(t.proprietaire)} le ${date(t.ouvertLe)} · Fermé par ${echapper(t.fermePar)} le ${date(t.fermeLe)} · ${messages.length} message(s)</div></header>
<main>
${messages.map(message).join('\n')}
</main></body></html>
`;
}

module.exports = { rendre, echapper };
