// Máy chủ phân tích: chạy sẵn vài tiến trình Pikafish (cờ tướng) và Stockfish (cờ vua), giao thức UCI, trả lời POST /api/analyse.
// Kèm chơi online (server/online.js): /api/online/*.
// Không dùng thư viện ngoài. Biến môi trường:
//   PIKAFISH   đường dẫn file chạy (mặc định /opt/pikafish/pikafish); pikafish.nnue nằm cùng thư mục
//   STOCKFISH  đường dẫn file chạy (mặc định /opt/stockfish/stockfish, mạng nơ-ron nằm sẵn trong file). Thiếu file thì
//              cờ vua trả 503 và trang web tự dùng máy trong trình duyệt
//   SF_ENGINES số tiến trình Stockfish (mặc định 1)
//   ENGINES    số tiến trình Pikafish (mặc định 2), mỗi tiến trình 1 luồng
//   HASH_MB    bộ nhớ băm mỗi tiến trình (mặc định 64)
//   ENGINE_PORT  cổng nghe (mặc định 8080, chỉ 127.0.0.1). Không dùng PORT/HOST vì nền tảng
//                triển khai (Coolify…) hay tự gán chúng cho cả container (nginx đã giữ cổng 80).
'use strict';
const http = require('http');
const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs');
const online = require('./online.js');

// luật cờ vua để kiểm tra thế cờ trước khi gửi (Stockfish có thể treo với thế cờ vô lý); online.js đã nạp vua-engine.js
for (const f of [path.join(__dirname, 'vua-notation.js'), path.join(__dirname, '../site/js/vua-notation.js')]) if (fs.existsSync(f)) { require(f); break; }

const HASH_MB = Math.max(16, +process.env.HASH_MB || 64);
const PORT = +process.env.ENGINE_PORT || 8080;
const HOST = process.env.ENGINE_HOST || '127.0.0.1';
const MAX_QUEUE = 16; // quá số này trả 503 để máy khách dùng engine trong trình duyệt
const MAX_PER_IP = 3; // số yêu cầu đang chờ tối đa của một địa chỉ
const MAX_MS = 2000, MIN_MS = 100, MAX_PV = 5;

const FEN_RE = /^[rnbakcpRNBAKCP1-9]{1,9}(\/[rnbakcpRNBAKCP1-9]{1,9}){9} [wb]$/;
const FEN_VUA = /^[rnbqkpRNBQKP1-8]{1,8}(\/[rnbqkpRNBQKP1-8]{1,8}){7} [wb] (-|[KQkq]{1,4}) (-|[a-h][36])$/;
// mỗi môn một nhóm engine và một hàng đợi. fen(): kiểm tra và chuẩn hoá thế cờ, trả null nếu sai
const GAMES = {
  tuong: { bin: process.env.PIKAFISH || '/opt/pikafish/pikafish', n: Math.max(1, +process.env.ENGINES || 2), fen: (f) => (FEN_RE.test(f) ? f : null), tail: ' - - 0 1' },
  vua: {
    bin: process.env.STOCKFISH || '/opt/stockfish/stockfish', n: Math.max(1, +process.env.SF_ENGINES || 1), optional: true, tail: ' 0 1',
    fen: (f) => (FEN_VUA.test(f) && !globalThis.NotationVua.checkSetup(f) ? globalThis.CV.Pos.fromFen(f).toFen() : null),
  },
};
for (const g of Object.values(GAMES)) { g.pool = []; g.queue = []; }

class Engine {
  constructor(id, g) { this.id = id; this.g = g; this.busy = false; this.start(); }
  start() {
    this.buf = ''; this.job = null; this.ready = false;
    const p = (this.p = spawn(this.g.bin, [], { cwd: path.dirname(this.g.bin), stdio: ['pipe', 'pipe', 'ignore'] }));
    this.alive = true;
    p.on('error', (e) => log('engine', this.id, 'lỗi', e.message));
    p.stdin.on('error', () => { /* tiến trình đã thoát */ });
    p.on('exit', (code, sig) => {
      if (this.p !== p) return;
      log('engine', this.id, 'thoát', code ?? sig);
      this.alive = false; this.ready = false;
      if (this.job) this.finish(new Error('engine exited'));
      setTimeout(() => this.start(), 1000);
    });
    p.stdout.on('data', (d) => {
      this.buf += d;
      let i;
      while ((i = this.buf.indexOf('\n')) >= 0) { const line = this.buf.slice(0, i).trim(); this.buf = this.buf.slice(i + 1); this.line(line); }
    });
    this.send('uci');
    this.send('setoption name Threads value 1');
    this.send('setoption name Hash value ' + HASH_MB);
    this.send('isready');
  }
  send(s) { try { this.p.stdin.write(s + '\n'); } catch (e) { /* tiến trình đang khởi động lại */ } }
  line(l) {
    if (l === 'readyok') { this.ready = true; pump(this.g); return; }
    const j = this.job; if (!j) return;
    if (l.startsWith('info ') && l.includes(' multipv ') && l.includes(' pv ')) {
      // bỏ các dòng chưa chính xác (lowerbound/upperbound) giữa chừng
      if (/ (lower|upper)bound /.test(l)) return;
      const t = l.split(' '), at = (k) => t.indexOf(k);
      const k = +t[at('multipv') + 1], depth = +t[at('depth') + 1];
      const si = at('score'), kind = t[si + 1], val = +t[si + 2];
      const pv = t.slice(at('pv') + 1);
      if (!pv.length) return;
      // các dòng multipv của cùng một độ sâu đi cùng nhau; sang độ sâu mới thì giữ lại bộ cũ để bù chỗ thiếu
      if (k === 1 && depth !== j.depth) { if (j.cur.length) j.prev = j.cur; j.cur = []; j.depth = depth; }
      j.cur[k - 1] = { depth, pv, ...(kind === 'mate' ? { mate: val } : { cp: val }) };
    } else if (l.startsWith('bestmove')) {
      const best = l.split(' ')[1];
      const lines = [], seen = new Set();
      for (const x of j.cur.filter(Boolean).concat(j.prev.filter(Boolean))) {
        if (lines.length >= j.mpv || seen.has(x.pv[0])) continue;
        seen.add(x.pv[0]); lines.push(x);
      }
      if (!lines.length && best && best !== '(none)') lines.push({ depth: 0, pv: [best], cp: 0 });
      this.finish(null, { multi: lines.map((x) => ({ move: x.pv[0], pv: x.pv.slice(0, 12), cp: x.cp, mate: x.mate })), depth: lines.length ? Math.max(...lines.map((x) => x.depth)) : 0 });
    }
  }
  run(job) {
    this.busy = true; this.job = job; job.cur = []; job.prev = []; job.depth = 0;
    const p = this.p;
    job.timer = setTimeout(() => {
      log('engine', this.id, 'quá giờ, khởi động lại');
      this.alive = false; this.ready = false;
      if (this.job === job) this.finish(new Error('timeout'));
      p.kill('SIGKILL');
    }, job.ms + 5000);
    this.send('setoption name MultiPV value ' + job.mpv);
    this.send('position fen ' + job.fen + this.g.tail);
    this.send('go movetime ' + job.ms);
  }
  finish(err, res) {
    const j = this.job; this.job = null; this.busy = false;
    clearTimeout(j.timer);
    j.done(err, res);
    pump(this.g);
  }
}

const perIp = new Map();
function pump(g) {
  while (g.queue.length) {
    const e = g.pool.find((x) => x.alive && x.ready && !x.busy);
    if (!e) return;
    e.run(g.queue.shift());
  }
}

// bộ nhớ đệm: khai cuộc và các thế cờ hay gặp được hỏi lại rất nhiều
const cache = new Map(), CACHE_MAX = 5000;
function cacheGet(k) { const v = cache.get(k); if (v) { cache.delete(k); cache.set(k, v); } return v; }
function cacheSet(k, v) { cache.set(k, v); if (cache.size > CACHE_MAX) cache.delete(cache.keys().next().value); }

function analyse(game, fen, mpv, ms, ip) {
  const g = GAMES[game];
  return new Promise((resolve, reject) => {
    const key = game + '|' + fen + '|' + mpv + '|' + ms, hit = cacheGet(key);
    if (hit) return resolve({ ...hit, cached: true });
    if (!g.pool.length || g.queue.length >= MAX_QUEUE) return reject(Object.assign(new Error('busy'), { status: 503 }));
    const n = perIp.get(ip) || 0;
    if (n >= MAX_PER_IP) return reject(Object.assign(new Error('too many'), { status: 429 }));
    perIp.set(ip, n + 1);
    g.queue.push({
      fen, mpv, ms,
      done(err, res) {
        const m = perIp.get(ip) - 1; if (m > 0) perIp.set(ip, m); else perIp.delete(ip);
        if (err) return reject(err);
        cacheSet(key, res); resolve(res);
      },
    });
    pump(g);
  });
}

function send(res, status, body) {
  const s = JSON.stringify(body);
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'Access-Control-Allow-Origin': '*' });
  res.end(s);
}

const server = http.createServer((req, res) => {
  if (req.method === 'OPTIONS') {
    res.writeHead(204, { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Methods': 'POST, GET', 'Access-Control-Allow-Headers': 'Content-Type', 'Access-Control-Max-Age': '86400' });
    return res.end();
  }
  // sau proxy (Coolify/Traefik → nginx): nginx tính IP thật (module realip) và gửi qua X-Real-IP.
  // Không dùng phần đầu X-Forwarded-For vì client tự ghi được, lách giới hạn theo IP.
  // Máy chủ chỉ nghe 127.0.0.1 nên chỉ nginx gửi tới được.
  const ip = String(req.headers['x-real-ip'] || req.socket.remoteAddress).trim();
  if (online.handle(req, res, ip, send)) return;
  if (req.url === '/api/health') return send(res, 200, { ok: GAMES.tuong.pool.some((e) => e.ready), engines: GAMES.tuong.pool.length, queue: GAMES.tuong.queue.length, vua: { ok: GAMES.vua.pool.some((e) => e.ready), engines: GAMES.vua.pool.length, queue: GAMES.vua.queue.length }, cache: cache.size });
  if (req.url !== '/api/analyse' || req.method !== 'POST') return send(res, 404, { error: 'not found' });
  let body = '';
  req.on('data', (d) => { body += d; if (body.length > 2000) req.destroy(); });
  req.on('end', async () => {
    let q;
    try { q = JSON.parse(body); } catch (e) { return send(res, 400, { error: 'bad json' }); }
    if (!q || typeof q !== 'object') return send(res, 400, { error: 'bad json' });
    const game = q.game === undefined ? 'tuong' : String(q.game); // máy khách cũ và app iOS không gửi "game"
    if (!Object.hasOwn(GAMES, game)) return send(res, 400, { error: 'bad game' });
    const fen = GAMES[game].fen(String(q.fen || '').trim());
    if (!fen) return send(res, 400, { error: 'bad fen' });
    const mpv = Math.min(MAX_PV, Math.max(1, q.multipv | 0 || 1));
    const ms = Math.min(MAX_MS, Math.max(MIN_MS, q.ms | 0 || 1000));
    const t0 = Date.now();
    try {
      const r = await analyse(game, fen, mpv, ms, ip);
      send(res, 200, { ...r, ms: Date.now() - t0 });
    } catch (e) {
      send(res, e.status || 500, { error: e.message });
    }
  });
});

function log(...a) { console.log(new Date().toISOString(), ...a); }

server.on('error', (e) => { log('engine-server không mở được cổng', HOST + ':' + PORT, e.message); process.exit(1); });
for (const [name, g] of Object.entries(GAMES)) {
  if (g.optional && !fs.existsSync(g.bin)) { log(name + ': không có engine ở', g.bin, '(trang web dùng máy trong trình duyệt)'); continue; }
  for (let i = 0; i < g.n; i++) g.pool.push(new Engine(name + i, g));
}
server.listen(PORT, HOST, () => log('engine-server nghe', HOST + ':' + PORT, ...Object.entries(GAMES).map(([k, g]) => k + ' ' + g.pool.length), 'node', process.version));
