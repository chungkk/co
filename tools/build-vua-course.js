// Bước 2 (cờ vua): dựng lộ trình học khai cuộc từ sách khai cuộc (site/data/vua/book.json, xem build-vua-games.js).
// node build-vua-course.js → ../site/data/vua/course.json: chương → bài (tên biến) → các đường đi, cách làm như build-course.js của cờ tướng.
const fs = require('fs'), path = require('path');
require('../site/js/vua-engine.js');
const CV = globalThis.CV, { Pos } = CV;
const dir = path.join(__dirname, '../site/data/vua'), B = JSON.parse(fs.readFileSync(path.join(dir, 'book.json')));
const MIN_N = 10, MIN_SHARE = 0.14, OPEN_SHARE = 0.015, OPEN_PLY = 6, MIN_PLY = 12, MIN_WEIGHT = 3, PER_LESSON = 6, MIN_LESSON_W = 14, MAX_LESSONS = 14, MAX_EVAL = 160, EVAL_MS = 60;
const key = (p) => (p.h1 >>> 0).toString(36) + '.' + (p.h2 >>> 0).toString(36);
const CHAPTERS = [
  ['tay-ban-nha', 'Khai cuộc Tây Ban Nha (Ruy Lopez)', /^C[6-9]/],
  ['y', 'Khai cuộc Ý và Hai Mã', /^C5/],
  ['e4-e5-khac', 'e4 e5: Scotland, Nga, Vienna, Gambit Vua', /^C[2-4]/],
  ['sicilia-mo', 'Phòng thủ Sicilia: thế mở', /^B(3[2-9]|[4-9])/],
  ['sicilia-khac', 'Phòng thủ Sicilia: các hệ thống khác', /^B(2|3[01])/],
  ['phap', 'Phòng thủ Pháp', /^C[01]/],
  ['caro-kann', 'Phòng thủ Caro-Kann', /^B1/],
  ['e4-khac', 'Scandinavia, Pirc, Alekhine, Hiện đại', /^B0/],
  ['gambit-hau', 'Gambit Hậu', /^D[23456]/],
  ['slav', 'Phòng thủ Slav và bán Slav', /^D[14]/],
  ['london', 'London và các khai cuộc Tốt Hậu', /^(D0|A4)/],
  ['nimzo', 'Nimzo-Ấn Độ, Ấn Độ cánh Hậu, Catalan', /^E[0-5]/],
  ['an-do-vua', 'Ấn Độ cánh Vua, Grünfeld, Benoni', /^(E[6-9]|D[789]|A[5-7])/],
  ['ha-lan', 'Phòng thủ Hà Lan', /^A[89]/],
  ['canh', 'Khai cuộc Anh, Réti', /^A[0-3]/],
];
// bán Slav (D43–D49) đi cùng Slav, phần D4x còn lại là Gambit Hậu
const chapter = (n) => (/^D4[3-9]/.test(n) ? CHAPTERS[9] : /^D4/.test(n) ? CHAPTERS[8] : CHAPTERS.find((c) => c[2].test(n)));
const leaves = [];
(function walk(p, moves, w, eco) {
  const k = key(p); eco = B.eco[k] || eco;
  const e = B.pos[k], legal = e ? p.legalMoves() : [], mv = (e || []).filter((x) => legal.includes(x[0])), tot = mv.reduce((s, x) => s + x[1], 0);
  let next = 0;
  for (const [m, n] of mv) {
    const share = n / tot;
    if (n < MIN_N || share < (moves.length < OPEN_PLY ? OPEN_SHARE : MIN_SHARE) || w * share < MIN_WEIGHT) continue;
    const q = p.clone(); q.make(m); if (q.repCount() > 1) continue;
    next++; walk(q, moves.concat(m), w * share, eco);
  }
  if (!next && moves.length >= MIN_PLY && eco) leaves.push({ moves, w, eco, end: p });
})(Pos.start(), [], B.games, null);
leaves.sort((a, b) => b.w - a.w);
const ends = new Set(), search = new CV.Search(), lessons = new Map(); let dup = 0, bad = 0;
for (const l of leaves) {
  const full = B.names[l.eco], ch = chapter(full), k = key(l.end); if (!ch) throw new Error('không có chương ' + full);
  if (ends.has(k)) { dup++; continue; } ends.add(k);
  // tên bài: khai cuộc + biến đầu tiên, phần sau dấu phẩy là nhánh con
  const code = full.slice(0, 3), name = full.slice(6).split(', ')[0], id = ch[0] + '|' + name;
  if (!lessons.has(id)) lessons.set(id, { ch: ch[0], name, codes: new Set(), w: 0, lines: [] });
  const L = lessons.get(id); L.w += l.w; if (L.lines.length >= PER_LESSON) continue;
  if (L.lines.some((x) => { const d = x.moves.findIndex((m, i) => m !== l.moves[i]); return d < 0 || d > 17; })) continue;
  const r = search.run(l.end.clone(), { timeMs: EVAL_MS, multipv: 1 });
  if (!r.multi[0] || Math.abs(r.multi[0].score) > MAX_EVAL) { bad++; continue; }
  L.codes.add(code); L.lines.push(l);
}
const enc = (m) => { const f = m & 127, t = (m >> 7) & 127; return '' + (f & 7) + (f >> 3) + (t & 7) + (m >> 14 ? '..qrbn'[m >> 14] : t >> 3); };
const hash = (s) => { let h = 2166136261; for (const c of s) h = Math.imul(h ^ c.charCodeAt(0), 16777619); return (h >>> 0).toString(36); };
const out = CHAPTERS.map(([id, title]) => ({ id, title,
  lessons: [...lessons.values()].filter((x) => x.ch === id && x.lines.length && x.w >= MIN_LESSON_W).sort((a, b) => b.w - a.w).slice(0, MAX_LESSONS).map((x) => ({ title: x.name, eco: [...x.codes].sort().join(', '), lines: x.lines.map((l) => { const m = l.moves.map(enc).join(''); return { id: hash(m), m }; }) })) })).filter((c) => c.lessons.length);
const all = out.flatMap((c) => c.lessons.flatMap((l) => l.lines));
if (new Set(all.map((x) => x.id)).size !== all.length) throw new Error('trùng id');
fs.writeFileSync(path.join(dir, 'course.json'), JSON.stringify({ games: B.games, chapters: out }));
for (const c of out) console.log(c.title, '·', c.lessons.length, 'bài ·', c.lessons.reduce((s, l) => s + l.lines.length, 0), 'biến ·', c.lessons.slice(0, 3).map((l) => l.title).join(' | '));
console.log('đường', leaves.length, 'trùng', dup, 'lệch thế', bad, 'biến', all.length);
