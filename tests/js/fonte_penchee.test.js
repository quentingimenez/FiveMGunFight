'use strict';
// Textes penchés des pages NUI : la dernière lettre ne doit jamais être coupée.
// Le navigateur qui penche lui-même une fonte droite garde la largeur des
// lettres droites : le haut de la dernière dépasse et se fait couper. La fonte
// gunfight-display-800-italic.woff2 porte la place qui manque ; ces tests la
// lisent telle quelle et vérifient que toute page qui penche du texte l'utilise.
// Lancer depuis la racine : node --test tests/js/fonte_penchee.test.js
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');

const RESOURCES = path.join(__dirname, '..', '..', 'server-data', 'resources', '[gunfight]');
const FONT = 'gunfight-display-800-italic.woff2';
const SOURCE = 'saira-condensed-800.woff2';
// Un pixel de flou dépasse toujours de l'encre : 60 millièmes de la taille
// suffisent de 13 à 76 px (mesure citée dans scripts/generer_fonte_penchee.py).
const MARGIN = 60;

// ---------------------------------------------------------------- pages NUI
function walk(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const full = path.join(dir, e.name);
    return e.isDirectory() ? walk(full) : [full];
  });
}

const stripCss = (text) => text.replace(/\/\*[\s\S]*?\*\//g, '');
const FONT_FACE = /@font-face\s*\{[^}]*\}/g;
const SLANTED = /\b(?:italic|oblique)\b/;

function readPage(name) {
  const html = path.join(RESOURCES, name, 'html');
  const files = walk(html);
  const css = files.filter((f) => f.endsWith('.css'))
    .map((file) => ({ file, text: stripCss(fs.readFileSync(file, 'utf8')) }));
  const others = files.filter((f) => /\.(?:html|js)$/.test(f)).map((f) => fs.readFileSync(f, 'utf8'));
  // Une page qui embarque Saira Condensed peut pencher du texte sans l'écrire
  // (<em>, <i>) : elle suit la règle même si elle n'en a pas encore.
  const slanted = css.some((s) => /Saira Condensed/.test(s.text) || SLANTED.test(s.text.replace(FONT_FACE, '')))
    || others.some((t) => SLANTED.test(t));
  return { name, html, css, slanted };
}

const pages = fs.readdirSync(RESOURCES)
  .filter((name) => fs.existsSync(path.join(RESOURCES, name, 'html')))
  .map(readPage);
const slantedPages = pages.filter((p) => p.slanted);

test('finds the NUI pages that slant text', () => {
  // Garde du test lui-même : une recherche cassée ne doit pas passer au vert.
  assert.ok(slantedPages.length >= 8, slantedPages.map((p) => p.name).join(', '));
});

for (const page of slantedPages) {
  test(`${page.name} draws slanted text with the embedded italic font`, () => {
    const faces = page.css.flatMap((s) => (s.text.match(FONT_FACE) || []).map((face) => ({ face, file: s.file })))
      .filter(({ face }) => /font-style:\s*italic/.test(face));
    assert.equal(faces.length, 1, 'exactly one italic @font-face');
    const [{ face, file }] = faces;
    assert.match(face, /font-family:\s*["']Saira Condensed["']/);
    assert.match(face, /font-weight:\s*800/);
    const url = /url\(["']([^"']+)["']\)/.exec(face);
    assert.ok(url, face);
    const font = path.resolve(path.dirname(file), url[1]);
    assert.equal(font, path.join(page.html, 'fonts', FONT));
    assert.ok(fs.existsSync(font), font);
    // La feuille qui déclare la fonte doit être chargée par la page.
    const index = fs.readFileSync(path.join(page.html, 'index.html'), 'utf8');
    const sheet = path.relative(page.html, file).replace(/\\/g, '/');
    assert.ok(index.includes(sheet), `${sheet} is not loaded by index.html`);
    const manifest = fs.readFileSync(path.join(RESOURCES, page.name, 'fxmanifest.lua'), 'utf8');
    assert.ok(manifest.includes(`'html/fonts/${FONT}'`), 'font missing from files {}');
  });

  test(`${page.name} forbids the browser from slanting upright fonts`, () => {
    const root = page.css.some((s) => /:root\s*\{[^}]*font-synthesis-style:\s*none\s*;/.test(s.text));
    assert.ok(root, ':root { font-synthesis-style: none; }');
  });

  test(`${page.name} never slants the label font`, () => {
    for (const { file, text } of page.css) {
      for (const [, selector, body] of text.replace(FONT_FACE, '').matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
        if (!SLANTED.test(body)) continue;
        assert.doesNotMatch(body, /--gf-font-label|--gf-mono|JetBrains/, `${path.basename(file)} ${selector.trim()}`);
      }
    }
  });
}

test('every page ships the same font', () => {
  const copies = slantedPages.map((p) => fs.readFileSync(path.join(p.html, 'fonts', FONT)));
  for (const copy of copies) assert.ok(copy.equals(copies[0]));
});

// ------------------------------------------------------- lecture de la fonte
const KNOWN = ['cmap', 'head', 'hhea', 'hmtx', 'maxp', 'name', 'OS/2', 'post', 'cvt ', 'fpgm', 'glyf', 'loca',
  'prep', 'CFF ', 'VORG', 'EBDT', 'EBLC', 'gasp', 'hdmx', 'kern', 'LTSH', 'PCLT', 'VDMX', 'vhea', 'vmtx', 'BASE',
  'GDEF', 'GPOS', 'GSUB'];

function readTables(file) {
  const raw = fs.readFileSync(file);
  assert.equal(raw.toString('latin1', 0, 4), 'wOF2');
  let at = 48;
  const base128 = () => {
    let value = 0;
    for (;;) {
      const byte = raw[at++];
      value = value * 128 + (byte & 127);
      if (!(byte & 128)) return value;
    }
  };
  const entries = [];
  for (let i = 0; i < raw.readUInt16BE(12); i += 1) {
    const flags = raw[at++];
    let tag = KNOWN[flags & 63];
    if ((flags & 63) === 63) { tag = raw.toString('latin1', at, at + 4); at += 4; }
    assert.ok(tag, `unknown woff2 table ${flags & 63}`);
    const version = flags >> 6;
    // Pour glyf et loca, la version 3 veut dire « sans transformation ».
    assert.equal(version, tag === 'glyf' || tag === 'loca' ? 3 : 0, `transformed table ${tag}`);
    entries.push({ tag, length: base128() });
  }
  const data = zlib.brotliDecompressSync(raw.subarray(at, at + raw.readUInt32BE(20)));
  const tables = {};
  let offset = 0;
  for (const { tag, length } of entries) {
    tables[tag] = data.subarray(offset, offset + length);
    offset += length;
  }
  return tables;
}

function readCoverage(t, at) {
  const glyphs = new Map();
  const count = t.readUInt16BE(at + 2);
  for (let i = 0; i < count; i += 1) {
    if (t.readUInt16BE(at) === 1) { glyphs.set(t.readUInt16BE(at + 4 + 2 * i), i); continue; }
    const p = at + 4 + 6 * i;
    for (let g = t.readUInt16BE(p); g <= t.readUInt16BE(p + 2); g += 1) {
      glyphs.set(g, t.readUInt16BE(p + 4) + g - t.readUInt16BE(p));
    }
  }
  return glyphs;
}

function classOf(t, at, glyph) {
  const first = t.readUInt16BE(at + 2);
  if (t.readUInt16BE(at) === 1) {
    const i = glyph - first;
    return i >= 0 && i < t.readUInt16BE(at + 4) ? t.readUInt16BE(at + 6 + 2 * i) : 0;
  }
  for (let i = 0; i < first; i += 1) {
    const p = at + 4 + 6 * i;
    if (glyph >= t.readUInt16BE(p) && glyph <= t.readUInt16BE(p + 2)) return t.readUInt16BE(p + 4);
  }
  return 0;
}

const valueSize = (format) => 2 * [...format.toString(2)].filter((b) => b === '1').length;
function advanceOf(t, at, format) {
  assert.equal(format & ~4, 0, 'only advance widths are expected');
  return format & 4 ? t.readInt16BE(at) : 0;
}

// Applique une recherche GPOS à la position i ; renvoie les avances ajoutées,
// ou null si rien ne correspond. Suffit aux types que la fonte utilise.
function applyLookup(t, list, index, run, i) {
  const lookup = list + t.readUInt16BE(list + 2 + 2 * index);
  const type = t.readUInt16BE(lookup);
  for (let s = 0; s < t.readUInt16BE(lookup + 4); s += 1) {
    const sub = lookup + t.readUInt16BE(lookup + 6 + 2 * s);
    const result = applySubtable(t, list, type, sub, run, i);
    if (result) return result;
  }
  return null;
}

function applySubtable(t, list, type, sub, run, i) {
  const format = t.readUInt16BE(sub);
  const u16 = (offset) => t.readUInt16BE(sub + offset);
  if (type === 1) {
    const rank = readCoverage(t, sub + u16(2)).get(run[i]);
    if (rank === undefined) return null;
    const at = format === 1 ? sub + 6 : sub + 8 + rank * valueSize(u16(4));
    return [advanceOf(t, at, u16(4))];
  }
  if (type === 2) {
    const rank = readCoverage(t, sub + u16(2)).get(run[i]);
    if (rank === undefined || i + 1 >= run.length) return null;
    const [f1, f2] = [u16(4), u16(6)];
    const size = valueSize(f1) + valueSize(f2);
    let record;
    if (format === 1) {
      const set = sub + u16(10 + 2 * rank);
      for (let p = 0; p < t.readUInt16BE(set); p += 1) {
        const at = set + 2 + p * (2 + size);
        if (t.readUInt16BE(at) === run[i + 1]) record = at + 2;
      }
      if (record === undefined) return null;
    } else {
      const c1 = classOf(t, sub + u16(8), run[i]);
      const c2 = classOf(t, sub + u16(10), run[i + 1]);
      record = sub + 16 + (c1 * u16(14) + c2) * size;
    }
    return [advanceOf(t, record, f1), advanceOf(t, record + valueSize(f1), f2)];
  }
  assert.equal(type, 8, `unexpected lookup type ${type}`);
  assert.equal(format, 3, `unexpected chain format ${format}`);
  let at = 2;
  const sequence = () => {
    const n = u16(at);
    const covers = Array.from({ length: n }, (_, k) => readCoverage(t, sub + u16(at + 2 + 2 * k)));
    at += 2 + 2 * n;
    return covers;
  };
  const [before, input, after] = [sequence(), sequence(), sequence()];
  if (!before.every((c, k) => c.has(run[i - 1 - k]))) return null;
  if (!input.every((c, k) => c.has(run[i + k]))) return null;
  if (!after.every((c, k) => c.has(run[i + input.length + k]))) return null;
  const added = input.map(() => 0);
  for (let r = 0; r < u16(at); r += 1) {
    const position = u16(at + 2 + 4 * r);
    const nested = applyLookup(t, list, u16(at + 4 + 4 * r), run, i + position);
    if (nested) added[position] += nested[0];
  }
  return added;
}

function readFont(file) {
  const tables = readTables(file);
  const { cmap, head, hhea, hmtx, glyf, loca, GPOS } = tables;
  const advances = hhea.readUInt16BE(34);
  const advance = (g) => hmtx.readUInt16BE(4 * Math.min(g, advances - 1));
  const glyphAt = (g) => (head.readInt16BE(50) ? loca.readUInt32BE(4 * g) : 2 * loca.readUInt16BE(2 * g));
  const box = (g) => (glyphAt(g) === glyphAt(g + 1) ? null
    : { xMin: glyf.readInt16BE(glyphAt(g) + 2), xMax: glyf.readInt16BE(glyphAt(g) + 6) });

  const chars = new Map();
  for (let i = 0; i < cmap.readUInt16BE(2); i += 1) {
    const sub = cmap.readUInt32BE(8 + 8 * i);
    if (cmap.readUInt16BE(sub) !== 4) continue;
    const double = cmap.readUInt16BE(sub + 6);
    for (let s = 0; s < double; s += 2) {
      const end = cmap.readUInt16BE(sub + 14 + s);
      const start = cmap.readUInt16BE(sub + 16 + double + s);
      const delta = cmap.readUInt16BE(sub + 16 + 2 * double + s);
      const rangeAt = sub + 16 + 3 * double + s;
      const range = cmap.readUInt16BE(rangeAt);
      for (let c = start; c <= end && c !== 0xffff; c += 1) {
        const raw = range ? cmap.readUInt16BE(rangeAt + range + 2 * (c - start)) : c;
        const glyph = raw ? (raw + delta) & 0xffff : 0;
        if (glyph) chars.set(String.fromCharCode(c), glyph);
      }
    }
  }

  // Recherches de la fonction « dist », pour chaque système d'écriture.
  const scripts = GPOS.readUInt16BE(4);
  const features = GPOS.readUInt16BE(6);
  const list = GPOS.readUInt16BE(8);
  const distOf = (langSys) => {
    const found = [];
    for (let i = 0; i < GPOS.readUInt16BE(langSys + 4); i += 1) {
      const record = features + 2 + 6 * GPOS.readUInt16BE(langSys + 6 + 2 * i);
      if (GPOS.toString('latin1', record, record + 4) !== 'dist') continue;
      const feature = features + GPOS.readUInt16BE(record + 4);
      for (let k = 0; k < GPOS.readUInt16BE(feature + 2); k += 1) found.push(GPOS.readUInt16BE(feature + 4 + 2 * k));
    }
    return found.sort((a, b) => a - b);
  };
  const dist = {};
  for (let i = 0; i < GPOS.readUInt16BE(scripts); i += 1) {
    const tag = GPOS.toString('latin1', scripts + 2 + 6 * i, scripts + 6 + 6 * i);
    const script = scripts + GPOS.readUInt16BE(scripts + 6 + 6 * i);
    if (GPOS.readUInt16BE(script)) dist[tag] = distOf(script + GPOS.readUInt16BE(script));
    for (let k = 0; k < GPOS.readUInt16BE(script + 2); k += 1) {
      const lang = GPOS.toString('latin1', script + 4 + 6 * k, script + 8 + 6 * k);
      dist[`${tag}/${lang}`] = distOf(script + GPOS.readUInt16BE(script + 8 + 6 * k));
    }
  }
  // Avances ajoutées à chaque lettre d'un texte par « dist ».
  const added = (text) => {
    const run = [...text].map((c) => chars.get(c));
    const total = run.map(() => 0);
    for (const lookup of dist.latn) {
      for (let i = 0; i < run.length;) {
        const values = applyLookup(GPOS, list, lookup, run, i);
        if (values) values.forEach((v, k) => { total[i + k] += v; });
        // Une paire dont la seconde valeur est utilisée est consommée entière.
        i += values && values.length > 1 ? 2 : 1;
      }
    }
    return total;
  };
  return { chars, advance, box, dist, added, italicAngle: tables.post.readInt32BE(4) / 65536, name: tables.name };
}

// Toutes les versions d'un nom de la fonte, réunies.
function nameOf(table, wanted) {
  const strings = table.readUInt16BE(4);
  const found = [];
  for (let i = 0; i < table.readUInt16BE(2); i += 1) {
    const at = 6 + 12 * i;
    if (table.readUInt16BE(at + 6) !== wanted) continue;
    const start = strings + table.readUInt16BE(at + 10);
    found.push(table.toString('latin1', start, start + table.readUInt16BE(at + 8)).replace(/\0/g, ''));
  }
  return found.join(' ');
}

const fontDir = path.join(RESOURCES, 'gf_ui', 'html', 'fonts');
const loadFont = () => readFont(path.join(fontDir, FONT));
// Les lettres posées sur une autre (accents combinants) n'ont pas de largeur.
const drawn = (font) => [...font.chars].filter(([, g]) => font.advance(g) > 0 && font.box(g));

test('the font really is slanted', () => {
  const font = loadFont();
  assert.ok(font.italicAngle < -10, String(font.italicAngle));
  // Un I droit est plus étroit que sa chasse ; penché, son encre en sort.
  const stem = font.chars.get('I');
  assert.ok(font.box(stem).xMax > font.advance(stem));
});

test('the font was built from the upright font of every page', () => {
  // L'empreinte de la fonte d'origine est écrite dans la fonte penchée.
  const origin = nameOf(loadFont().name, 3);
  for (const page of slantedPages) {
    const source = fs.readFileSync(path.join(page.html, 'fonts', SOURCE));
    const hash = crypto.createHash('sha256').update(source).digest('hex');
    assert.ok(origin.endsWith(`;${hash}`), `${page.name}: run scripts/generer_fonte_penchee.py`);
  }
});

test('the last letter of any text fits in its own width', () => {
  const font = loadFont();
  assert.ok(drawn(font).length > 200);
  for (const [char, glyph] of drawn(font)) {
    for (const text of [char, `A${char}`]) {
      const reserve = font.added(text).at(-1);
      const missing = Math.max(0, font.box(glyph).xMax + MARGIN - font.advance(glyph));
      assert.equal(reserve, missing, text);
    }
  }
});

test('a letter before a space fits too, and the gap between words stays the same', () => {
  // Un retour à la ligne tombe après une espace : la lettre d'avant finit la ligne.
  const font = loadFont();
  for (const space of [' ', ' ']) {
    for (const [char, glyph] of drawn(font)) {
      const [letter, gap] = font.added(`${char}${space}A`);
      const missing = Math.max(0, font.box(glyph).xMax + MARGIN - font.advance(glyph));
      assert.equal(letter, missing, char);
      assert.equal(letter + gap, 0, char);
    }
  }
});

test('letters inside a word keep their spacing', () => {
  const font = loadFont();
  for (const [char] of drawn(font)) assert.equal(font.added(`${char}A`)[0], 0, char);
});

test('the reserve applies whatever the script or language', () => {
  const { dist } = loadFont();
  assert.ok(dist.latn && dist.DFLT, Object.keys(dist).join(', '));
  for (const [system, lookups] of Object.entries(dist)) assert.deepEqual(lookups, dist.latn, system);
  assert.ok(dist.latn.length > 0);
});

test('the modified font does not use the name reserved by its licence', () => {
  const { name } = loadFont();
  assert.match(nameOf(name, 1), /Gunfight Display/);
  for (const id of [1, 3, 4, 6, 16]) assert.doesNotMatch(nameOf(name, id), /saira/i, `name ${id}`);
});
