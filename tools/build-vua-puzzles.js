// Dựng bộ bài tập cờ vua từ cơ sở dữ liệu bài tập Lichess (CC0, https://database.lichess.org/#puzzles).
// zstd -dc lichess_db_puzzle.csv.zst | node build-vua-puzzles.js → ../site/data/vua/puzzles/
const fs = require('fs'), path = require('path'), readline = require('readline');
require('../site/js/vua-engine.js');
const { Pos } = globalThis.CV;
const MATES = ['smotheredMate', 'backRankMate', 'anastasiaMate', 'arabianMate', 'bodenMate', 'doubleBishopMate', 'dovetailMate', 'hookMate', 'killBoxMate', 'vukovicMate'];
const has = (t) => (th) => th.includes(t), any = (...a) => (th) => a.some((x) => th.includes(x));
const notMate = (th) => !th.includes('mate');
// id, tên, số bài, khoảng độ khó, điều kiện, đòn chính (null = lấy theo bài)
const SETS = [
  ['chieu-bi-1', 'Chiếu bí 1 nước', 150, 400, 1700, has('mateIn1')],
  ['chieu-bi-2', 'Chiếu bí 2 nước', 200, 600, 2100, has('mateIn2')],
  ['chieu-bi-3', 'Chiếu bí 3 nước', 150, 900, 2500, has('mateIn3')],
  ['chieu-bi-4', 'Chiếu bí 4 nước trở lên', 100, 1200, 2900, any('mateIn4', 'mateIn5')],
  ['bat-doi', 'Bắt đôi', 120, 600, 2100, (t) => t.includes('fork') && notMate(t), 'fork'],
  ['ghim-xien', 'Ghim quân, xiên quân', 120, 700, 2200, (t) => (t.includes('pin') || t.includes('skewer')) && notMate(t)],
  ['don-mo', 'Đòn mở, chiếu đôi', 120, 700, 2200, (t) => (t.includes('discoveredAttack') || t.includes('doubleCheck')) && notMate(t)],
  ['keo-du-quan', 'Kéo và dụ quân', 120, 900, 2400, (t) => any('deflection', 'attraction', 'capturingDefender', 'interference')(t) && notMate(t)],
  ['bay-quan', 'Bẫy quân', 80, 900, 2200, (t) => t.includes('trappedPiece') && notMate(t), 'trappedPiece'],
  ['thi-quan', 'Thí quân', 120, 1000, 2500, (t) => t.includes('sacrifice') && notMate(t), 'sacrifice'],
  ['nuoc-tham-lang', 'Nước đi thầm lặng, nước phòng thủ', 80, 1200, 2500, (t) => any('quietMove', 'defensiveMove', 'intermezzo')(t) && notMate(t)],
  ['tot-phong-cap', 'Tốt thông và phong cấp', 80, 800, 2200, (t) => any('promotion', 'advancedPawn')(t) && notMate(t)],
  ['tan-cuoc-tot', 'Tàn cuộc Tốt', 100, 700, 2400, (t) => t.includes('pawnEndgame') && notMate(t), 'pawnEndgame'],
  ['tan-cuoc-xe', 'Tàn cuộc Xe', 100, 800, 2300, (t) => t.includes('rookEndgame') && notMate(t), 'rookEndgame'],
  ['tan-cuoc-khac', 'Tàn cuộc Hậu, Tượng, Mã', 100, 900, 2300, (t) => any('queenEndgame', 'bishopEndgame', 'knightEndgame')(t) && notMate(t)],
];
// đòn ghi trong bài: cụ thể trước, chung chung sau
const PRI = [...MATES, 'underPromotion', 'enPassant', 'doubleCheck', 'skewer', 'fork', 'trappedPiece', 'pin', 'discoveredAttack', 'interference', 'capturingDefender', 'deflection', 'attraction', 'intermezzo', 'xRayAttack', 'zugzwang', 'clearance', 'quietMove', 'defensiveMove', 'promotion', 'advancedPawn', 'sacrifice', 'pawnEndgame', 'rookEndgame', 'queenEndgame', 'bishopEndgame', 'knightEndgame', 'hangingPiece', 'attackingF2F7', 'exposedKing', 'kingsideAttack', 'queensideAttack'];
const PREF = { 'ghim-xien': ['pin', 'skewer'], 'don-mo': ['doubleCheck', 'discoveredAttack'], 'keo-du-quan': ['deflection', 'attraction', 'capturingDefender', 'interference'], 'nuoc-tham-lang': ['quietMove', 'defensiveMove', 'intermezzo'], 'tot-phong-cap': ['underPromotion', 'promotion', 'advancedPawn'], 'tan-cuoc-khac': ['queenEndgame', 'bishopEndgame', 'knightEndgame'] };

const pool = SETS.map(() => []); let rows = 0;
const rl = readline.createInterface({ input: process.stdin });
rl.on('line', (l) => {
  const c = l.split(','); if (c.length < 8 || c[0] === 'PuzzleId') return; rows++;
  const rating = +c[3], dev = +c[4], popularity = +c[5], plays = +c[6];
  if (dev > 90 || popularity < 93 || plays < 1500) return; // bài được nhiều người giải và đánh giá tốt
  const th = c[7].split(' ');
  SETS.forEach((s, i) => { if (rating >= s[3] && rating <= s[4] && s[5](th)) pool[i].push({ id: c[0], fen: c[1], mv: c[2], rating, th, q: popularity * 100 + Math.min(plays, 50000) / 1000 }); });
});
rl.on('close', () => {
  const dir = path.join(__dirname, '../site/data/vua/puzzles'); fs.mkdirSync(dir, { recursive: true });
  const seen = new Set(), index = []; let total = 0;
  SETS.forEach(([id, title, want, lo, hi, , main], i) => {
    // chia đều theo độ khó: mỗi khoảng lấy bài được đánh giá tốt nhất, chưa dùng ở bộ khác
    const bins = 20, items = [];
    for (let b = 0; b < bins; b++) {
      const a = lo + (hi - lo) * b / bins, z = lo + (hi - lo) * (b + 1) / bins, need = Math.round(want * (b + 1) / bins) - items.length;
      const cand = pool[i].filter((p) => p.rating >= a && (p.rating < z || b === bins - 1) && !seen.has(p.id)).sort((x, y) => y.q - x.q || (x.id < y.id ? -1 : 1));
      for (const p of cand.slice(0, need)) { seen.add(p.id); items.push(p); }
    }
    const out = items.sort((x, y) => x.rating - y.rating).map((p) => {
      const pos = Pos.fromFen(p.fen), us = p.mv.split(' ');
      const m0 = pos.fromUci(us[0]); if (!m0) throw new Error('nước mở bài sai ' + p.id);
      pos.make(m0); pos.setHistory([]);
      const fen = pos.toFen(), sol = [], q = Pos.fromFen(fen);
      for (const u of us.slice(1)) { const m = q.fromUci(u); if (!m) throw new Error('lời giải sai ' + p.id + ' ' + u); sol.push(m); q.make(m); }
      const mate = p.th.includes('mate'), o = q.outcome();
      if (mate !== !!(o && o.reason === 'mate') || sol.length % 2 === 0) throw new Error('đích không khớp ' + p.id);
      const cand = mate ? MATES : main ? [main] : (PREF[id] || []).concat(PRI), theme = cand.find((t) => p.th.includes(t));
      return Object.assign({ fen, n: (sol.length + 1) / 2, sol, rating: p.rating, lid: p.id }, theme ? { theme } : null, mate ? null : { goal: 'win' });
    });
    // app nhóm theo số nước: xếp bài ngắn trước, trong nhóm từ dễ tới khó
    out.sort((x, y) => x.n - y.n || x.rating - y.rating);
    fs.writeFileSync(path.join(dir, id + '.json'), JSON.stringify({ id, title, source: 'Lichess (CC0)', items: out }));
    index.push({ id, title, count: out.length }); total += out.length;
    console.log(id, out.length + '/' + want, 'từ', pool[i].length, 'độ khó', out[0].rating, '…', Math.max(...out.map((x) => x.rating)), 'có đòn', out.filter((x) => x.theme).length);
  });
  fs.writeFileSync(path.join(dir, 'index.json'), JSON.stringify(index));
  console.log('đọc', rows, 'bài, chọn', total);
});
