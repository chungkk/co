// Dựng lộ trình học khai cuộc từ sách khai cuộc đại sư (site/data/book.json, xem build-book.js).
// node build-course.js → ../site/data/course.json: chương → bài (thế trận ECCO) → biến (các nước, tối đa 24 nửa nước)
// Mỗi biến là một đường đi có thật trong cây nước đại sư: mỗi nước chiếm ≥ MIN_SHARE số ván ở thế cờ đó và có ≥ MIN_N ván
// (OPEN_PLY nửa nước đầu chỉ cần OPEN_SHARE để các khai cuộc ít gặp như liệt pháo, khởi mã cũng có mặt).
const fs = require('fs');
const path = require('path');
require('../site/js/engine.js');
const XQ = globalThis.XQ;
const { Pos } = XQ;
const B = JSON.parse(fs.readFileSync(path.join(__dirname, '../site/data/book.json')));
const MIN_N = 8, MIN_SHARE = 0.15, OPEN_SHARE = 0.02, OPEN_PLY = 8, MIN_PLY = 14, MIN_WEIGHT = 2, PER_LESSON = 6, MIN_LESSON_W = 12, MAX_EVAL = 250, EVAL_MS = 60;
const key = (p) => (p.h1 >>> 0).toString(36) + '.' + (p.h2 >>> 0).toString(36);

const CHAPTERS = [
  ['thuan-phao', 'Thuận pháo', /^D[0-2]/],
  ['liet-phao', 'Liệt pháo (nghịch pháo)', /^D[3-5]/],
  ['phao-dau-khac', 'Pháo đầu đối đơn đề mã, tam bộ hổ và các thế khác', /^B[0-2]/],
  ['phan-cung-ma', 'Pháo đầu đối phản cung mã', /^B[3-5]/],
  ['binh-phong-ma', 'Pháo đầu đối bình phong mã: cơ bản', /^C[0-2]/],
  ['qua-ha-xa', 'Pháo đầu đối bình phong mã: quá hà xa', /^C[34]/],
  ['ngu-luc-that-phao', 'Ngũ lục pháo, ngũ thất pháo đối bình phong mã', /^C[5-7]/],
  ['ngu-bat-phao', 'Tuần hà pháo, ngũ bát pháo đối bình phong mã', /^C[89]/],
  ['tien-nhan-chi-lo', 'Tiên nhân chỉ lộ', /^E[0-3]/],
  ['doi-binh', 'Đối binh cục', /^E4/],
  ['phi-tuong', 'Phi tượng cuộc', /^A[1-3]/],
  ['khoi-ma', 'Khởi mã cuộc', /^A4/],
  ['si-giac-qua-cung', 'Sĩ giác pháo và quá cung pháo', /^A[56]/],
];

// đi hết cây nước, giữ các đường đủ phổ biến
const leaves = [];
(function walk(p, moves, w, eco) {
  const k = key(p); eco = B.eco[k] || eco;
  const e = B.pos[k], legal = e ? p.legalMoves() : [];
  const mv = (e || []).filter((x) => legal.includes(x[0]));
  const tot = mv.reduce((s, x) => s + x[1], 0);
  let next = 0;
  for (const [m, n] of mv) {
    const share = n / tot;
    if (n < MIN_N || share < (moves.length < OPEN_PLY ? OPEN_SHARE : MIN_SHARE) || w * share < MIN_WEIGHT) continue;
    const q = p.clone(); q.make(m);
    if (q.repCount() > 1) continue;
    next++; walk(q, moves.concat(m), w * share, eco);
  }
  if (!next && moves.length >= MIN_PLY && eco) leaves.push({ moves, w, eco, end: p });
})(Pos.start(), [], B.games, null);
leaves.sort((a, b) => b.w - a.w);

// bỏ biến trùng: cùng thế cờ cuối, hoặc là ảnh gương (trái phải) của biến phổ biến hơn
const mir = (sq) => ((sq / 9) | 0) * 9 + 8 - (sq % 9);
const mirrorEnd = (moves) => { const p = Pos.start(); for (const m of moves) p.make(mir(m & 127) | (mir(m >> 7) << 7)); return key(p); };
const ends = new Set(), search = new XQ.Search();
const lessons = new Map();
let dup = 0, bad = 0;
for (const l of leaves) {
  const name = B.names[l.eco], ch = CHAPTERS.find((c) => c[2].test(l.eco));
  if (!name || !ch) continue;
  const k = key(l.end);
  if (ends.has(k) || ends.has(mirrorEnd(l.moves))) { dup++; continue; }
  ends.add(k);
  const id = ch[0] + '|' + name;
  if (!lessons.has(id)) lessons.set(id, { ch: ch[0], name, codes: new Set(), w: 0, lines: [] });
  const L = lessons.get(id); L.w += l.w;
  if (L.lines.length >= PER_LESSON) continue;
  // các biến trong một bài phải tách nhau trước nước thứ 9, không chỉ khác ở vài nước cuối
  if (L.lines.some((x) => { const d = x.moves.findIndex((m, i) => m !== l.moves[i]); return d < 0 || d > 17; })) continue;
  const r = search.run(l.end.clone(), { timeMs: EVAL_MS, multipv: 1 });
  if (!r.multi[0] || Math.abs(r.multi[0].score) > MAX_EVAL) { bad++; continue; } // một bên đã hỏng thế: không dạy
  L.codes.add(l.eco); L.lines.push(l);
}

const enc = (m) => { const f = m & 127, t = m >> 7; return '' + (f % 9) + ((f / 9) | 0) + (t % 9) + ((t / 9) | 0); };
const hash = (s) => { let h = 2166136261; for (const c of s) h = Math.imul(h ^ c.charCodeAt(0), 16777619); return (h >>> 0).toString(36); };
const out = CHAPTERS.map(([id, title]) => ({
  id, title,
  lessons: [...lessons.values()].filter((x) => x.ch === id && x.lines.length && x.w >= MIN_LESSON_W).sort((a, b) => b.w - a.w).map((x) => ({
    title: x.name, eco: [...x.codes].sort().join(', '),
    // id theo chính các nước đi: dựng lại dữ liệu không làm lệch tiến độ đã lưu
    lines: x.lines.map((l) => { const m = l.moves.map(enc).join(''); return { id: hash(m), m }; }),
  })),
})).filter((c) => c.lessons.length);
const all = out.flatMap((c) => c.lessons.flatMap((l) => l.lines));
if (new Set(all.map((x) => x.id)).size !== all.length) throw new Error('trùng id biến');
fs.writeFileSync(path.join(__dirname, '../site/data/course.json'), JSON.stringify({ games: B.games, chapters: out }));
for (const c of out) console.log(c.title, '·', c.lessons.length, 'bài ·', c.lessons.reduce((s, l) => s + l.lines.length, 0), 'biến');
console.log('đường đi', leaves.length, 'trùng', dup, 'lệch thế', bad, 'biến', all.length, 'độ dài', Math.min(...all.map((x) => x.m.length / 4)), '-', Math.max(...all.map((x) => x.m.length / 4)));
