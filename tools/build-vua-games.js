// Bước 1 (cờ vua): đọc ván từ các giải Lichess tường thuật (CC BY-SA 4.0, https://database.lichess.org/#broadcasts),
// giữ ván cờ chuẩn của kỳ thủ mạnh, dựng sách khai cuộc và các bộ ván kiện tướng.
// node build-vua-games.js <thư mục *.pgn.zst> <thư mục chess-openings *.tsv> → ../site/data/vua/book.json, ../site/data/vua/games/
const fs = require('fs'), path = require('path'), readline = require('readline'), { spawn, fork } = require('child_process');
require('../site/js/vua-engine.js'); require('../site/js/vua-notation.js');
const { Pos } = globalThis.CV, { tokens, strip } = globalThis.NotationVua, vn = require('./vua-names.js');
const MIN_AVG = 2400, MIN_ONE = 2300, MAXPLY = 26, MIN_POS = 12, MIN_MOVE = 2;
const key = (p) => (p.h1 >>> 0).toString(36) + '.' + (p.h2 >>> 0).toString(36);

// SAN → nước đi (nhanh hơn Notation vì chỉ so các thành phần)
const SAN = /^([KQRBN]?)([a-h]?)([1-8]?)x?([a-h])([1-8])(?:=?([QRBN]))?$/;
function sanMove(p, w) {
  const legal = p.legalMoves();
  if (w[0] === 'O') { const d = w === 'O-O' ? 2 : -2; return legal.find((m) => Math.abs(p.b[m & 127]) === 1 && ((m >> 7) & 127) - (m & 127) === d); }
  const x = w.match(SAN); if (!x) return;
  const k = x[1] ? ' KQRBN'.indexOf(x[1]) : 6, t = (8 - +x[5]) * 8 + (x[4].charCodeAt(0) - 97), pr = x[6] ? ' KQRBN'.indexOf(x[6]) : 0;
  const c = legal.filter((m) => { const f = m & 127; return Math.abs(p.b[f]) === k && ((m >> 7) & 127) === t && m >> 14 === pr && (!x[2] || (f & 7) === x[2].charCodeAt(0) - 97) && (!x[3] || 8 - (f >> 3) === +x[3]); });
  return c.length === 1 ? c[0] : undefined;
}

if (process.send) { // tiến trình con: một file
  const z = spawn('zstd', ['-dc', process.argv[2]]), games = []; let h = {}, total = 0;
  const rl = readline.createInterface({ input: z.stdout });
  rl.on('line', (l) => {
    const m = l.match(/^\[(\w+) "(.*)"\]/);
    if (m) { h[m[1]] = m[2]; return; }
    if (!l.startsWith('1.')) return;
    const g = h, w = +g.WhiteElo, b = +g.BlackElo; h = {}; total++;
    // bỏ ván máy đấu máy (TCEC, CCC…): sức cờ vượt mọi kỳ thủ hoặc tên giải nói rõ
    if (w > 2900 || b > 2900 || /\b(TCEC|CCC|CCRL|engines?|computer|bots?|stockfish|leela|lc0)\b/i.test([g.BroadcastName, g.Event, g.White, g.Black].join(' '))) return;
    if (!(w >= MIN_ONE && b >= MIN_ONE && (w + b) / 2 >= MIN_AVG) || (g.Variant && g.Variant !== 'Standard') || g.FEN || !['1-0', '0-1', '1/2-1/2'].includes(g.Result)) return;
    const toks = tokens(strip(l), false), p = Pos.start(), mv = [];
    for (const t of toks) { const x = t && sanMove(p, t); if (x === undefined || x === null) break; mv.push(x); p.make(x); }
    if (mv.length < 16 || mv.length < toks.length) return;
    // giá trị thế cờ do Stockfish của Lichess chấm sẵn, dùng để chọn ván hay
    const ev = [...l.matchAll(/\[%eval (#?-?[\d.]+)\]/g)].map((x) => (x[1][0] === '#' ? (x[1][1] === '-' ? -10 : 10) : Math.max(-10, Math.min(10, +x[1]))));
    const o = p.outcome();
    games.push({ w: g.White, b: g.Black, we: w, be: b, res: g.Result === '1-0' ? 1 : g.Result === '0-1' ? -1 : 0, d: g.Date || g.UTCDate, ev: g.BroadcastName || g.Event, tc: g.TimeControl || '', url: g.GameURL, m: mv, e: ev.length >= mv.length - 2 ? ev : null, mate: !!(o && o.reason === 'mate') });
  });
  rl.on('close', () => process.send({ games, total }, () => process.exit(0)));
} else (async () => {
  const [, , root, ecoDir] = process.argv, files = fs.readdirSync(root).filter((f) => f.endsWith('.zst')).sort();
  let total = 0; const all = [], q = files.slice();
  await Promise.all(Array.from({ length: 6 }, async () => {
    for (let f; (f = q.shift());) await new Promise((ok, no) => { const c = fork(__filename, [path.join(root, f)]); let got = false; c.on('message', (r) => { got = true; total += r.total; for (const g of r.games) all.push(g); }); c.on('exit', (x) => (got ? ok() : no(new Error(f + ' lỗi ' + x)))); });
  }));
  // cùng một ván có thể được tường thuật ở hai nơi
  const seen = new Set(), games = all.filter((g) => { const k = [g.w, g.b, g.d, g.m.slice(0, 40).join()].join('|'); return !seen.has(k) && seen.add(k); }).sort((a, b) => (a.d < b.d ? -1 : a.d > b.d ? 1 : a.url < b.url ? -1 : 1));
  console.log('đọc', total, 'ván, giữ', games.length, '(trùng', all.length - games.length + ')');

  // ---------- tên khai cuộc theo thế cờ ----------
  const eco = {}, names = {}; let id = 0; const idOf = {};
  for (const c of 'abcde') for (const l of fs.readFileSync(path.join(ecoDir, c + '.tsv'), 'utf8').trim().split('\n').slice(1)) {
    const [code, name, pgn] = l.split('\t'), p = Pos.start();
    for (const t of tokens(pgn, false)) { const m = sanMove(p, t); if (m === undefined) throw new Error(l); p.make(m); }
    const n = code + ' · ' + vn(name);
    if (!idOf[n]) { idOf[n] = (id++).toString(36); names[idOf[n]] = n; }
    eco[key(p)] = idOf[n];
  }
  // ---------- sách khai cuộc ----------
  const book = new Map();
  for (const g of games) {
    const p = Pos.start(); g.eco = null;
    for (let i = 0; i < g.m.length && i < 40; i++) {
      const k = key(p); if (eco[k]) g.eco = names[eco[k]];
      if (i < MAXPLY) {
        let e = book.get(k); if (!e) book.set(k, (e = { n: 0, mv: new Map() })); e.n++;
        let s = e.mv.get(g.m[i]); if (!s) e.mv.set(g.m[i], (s = [0, 0, 0, 0]));
        const r = g.res * p.side; s[0]++; s[r > 0 ? 1 : r === 0 ? 2 : 3]++;
      }
      p.make(g.m[i]);
    }
  }
  const pos = {};
  for (const [k, e] of book) {
    if (e.n < MIN_POS) continue;
    const mv = [...e.mv].filter(([, s]) => s[0] >= MIN_MOVE && s[0] / e.n >= 0.01).sort((a, b) => b[1][0] - a[1][0]);
    if (mv.length) pos[k] = mv.map(([m, s]) => [m, ...s]);
  }
  const out = path.join(__dirname, '../site/data/vua'); fs.mkdirSync(path.join(out, 'games'), { recursive: true });
  fs.writeFileSync(path.join(out, 'book.json'), JSON.stringify({ games: games.length, pos, eco, names }));
  console.log('thế cờ', Object.keys(pos).length, 'tên', id);

  // ---------- các bộ ván ----------
  const enc = (m) => { const f = m & 127, t = (m >> 7) & 127; return '' + (f & 7) + (f >> 3) + (t & 7) + (m >> 14 ? '..qrbn'[m >> 14] : t >> 3); };
  const slow = (g) => { const x = g.tc.match(/(\d+)\s*(m|\+|:|$)/); return (/\bm|min/.test(g.tc) ? +(g.tc.match(/(\d+)\s*m/) || [0, 0])[1] : x ? +x[1] / 60 : 0) >= 60; };
  // "hay": bên thua từng giữ thế cân bằng sau khai cuộc, thế cờ đổi dần chứ không phải một nước hỏng lớn
  const clean = (g) => { if (!g.e) return false; const win = g.res; let bad = 0; for (let i = 1; i < g.e.length; i++) if (Math.abs(g.e[i] - g.e[i - 1]) > 2.5 && Math.abs(g.e[i - 1]) < 3) bad++; return bad <= 1 && Math.min(...g.e.map((x) => x * (win || 1))) > -1.5; };
  const elo = (g) => g.we + g.be, short = (n) => n.split(',')[0];
  const used = new Set(), index = [];
  const PLAYERS = ['Carlsen, Magnus', 'Nakamura, Hikaru', 'Caruana, Fabiano', 'Gukesh D', 'Praggnanandhaa R', 'Arjun Erigaisi', 'Firouzja, Alireza', 'Abdusattorov, Nodirbek', 'Keymer, Vincent', 'Anand, Viswanathan', 'Ding, Liren', 'So, Wesley', 'Aronian, Levon', 'Giri, Anish', 'Hou, Yifan'];
  const norm = (s) => s.toLowerCase().replace(/[^a-z ]/g, ' ').split(/\s+/).filter(Boolean);
  const is = (n, who) => { const a = norm(n), b = norm(who); return b.filter((x) => x.length > 1).every((x) => a.includes(x)); };
  const VIET = ['Le, Quang Liem', 'Le, Tuan Minh', 'Nguyen, Ngoc Truong Son', 'Tran, Tuan Minh', 'Nguyen, Anh Khoi', 'Dao, Thien Hai', 'Nguyen, Van Huy', 'Bacskai Pham, Le Thao Nguyen', 'Vo, Thi Kim Phung', 'Banh, Gia Huy', 'Dinh, Nho Kiet', 'Tran, Minh Thang', 'Le, Thao Nguyen Pham', 'Hoang, Thi Bao Tram'];
  function add(cid, title, pick, want, reuse) {
    const list = pick.filter((g) => reuse || !used.has(g)).slice(0, want); if (list.length < 8) { console.log('bỏ', title, list.length); return; }
    list.forEach((g) => used.add(g));
    fs.writeFileSync(path.join(out, 'games', cid + '.json'), JSON.stringify({ id: cid, title, games: list.map((g) => ({ m: g.m.map(enc).join(''), r: g.w + ' ' + g.we, b: g.b + ' ' + g.be, res: g.res, ...(g.eco ? { eco: g.eco } : null), t: g.ev, d: g.d.replace(/\.\?\?/g, '').split('.').reverse().join('.'), url: g.url })) }));
    index.push({ id: cid, title, count: list.length }); console.log(title, list.length);
  }
  const best = games.filter((g) => g.res && clean(g) && g.m.length >= 40).sort((a, b) => slow(b) - slow(a) || elo(b) - elo(a));
  add('van-chon-loc', 'Ván chọn lọc: kỳ thủ hàng đầu', best.filter((g) => slow(g) && Math.min(g.we, g.be) >= 2600), 80);
  add('ky-thu-viet-nam', 'Kỳ thủ Việt Nam', best.filter((g) => VIET.some((v) => (g.res > 0 ? is(g.w, v) : is(g.b, v)))), 80, true);
  add('van-ngan', 'Thắng nhanh dưới 25 nước', games.filter((g) => g.res && g.e && g.m.length <= 50 && g.m.length >= 24 && Math.abs(g.e[g.e.length - 1]) > 2.5).sort((a, b) => slow(b) - slow(a) || elo(b) - elo(a)), 80);
  add('chieu-bi-tren-ban', 'Ván kết thúc bằng chiếu bí', games.filter((g) => g.mate && g.e).sort((a, b) => elo(b) - elo(a)), 60);
  for (const p of PLAYERS) add('ky-thu-' + norm(p).filter((x) => x.length > 1)[0], 'Ván thắng của ' + p.replace(/^(.*), (.*)$/, '$2 $1'), best.filter((g) => (g.res > 0 ? is(g.w, p) : is(g.b, p))), 40, true);
  for (const [cid, title, re] of [['khai-cuoc-tay-ban-nha', 'Khai cuộc Tây Ban Nha', /^C[6-9]/], ['khai-cuoc-y', 'Khai cuộc Ý', /^C5/], ['sicilia', 'Phòng thủ Sicilia', /^B[2-9]/], ['phong-thu-phap', 'Phòng thủ Pháp', /^C[01]/], ['caro-kann', 'Phòng thủ Caro-Kann', /^B1/], ['gambit-hau', 'Gambit Hậu và Slav', /^D[0-6]/], ['an-do', 'Các phòng thủ Ấn Độ', /^(E|D[789]|A[5-7])/], ['khai-cuoc-anh', 'Khai cuộc Anh, Réti', /^A[0-3]/]]) add(cid, title, best.filter((g) => g.eco && re.test(g.eco)), 60);
  add('tan-cuoc-dai', 'Ván dài, thắng bằng tàn cuộc', best.filter((g) => g.m.length >= 120), 50);
  fs.writeFileSync(path.join(out, 'games', 'index.json'), JSON.stringify(index));
})().catch((e) => { console.error(e); process.exit(1); });
