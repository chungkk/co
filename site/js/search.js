/* Tìm kiếm alpha-beta dùng chung cho các môn cờ (cờ tướng, cờ vua). Mỗi môn đưa vào lớp Pos riêng có:
   b, side, h1, h2, gen(capOnly), inCheck, make/unmake, makeNull/unmakeNull, isRep, hasBig, evalSide, legalMoves.
   Nước đi: ô đi | ô đến << 7 (cờ vua thêm quân phong cấp << 14). */
(function (G) {
  'use strict';
  const MATE = 30000, INF = 32000, MAXPLY = 96;

  /* cfg: VAL (giá trị quân theo mã), K (mã Tướng/Vua), histBits (số bit của một nước),
     stalemate: true = hết nước mà không bị chiếu là hòa (cờ vua), false = là thua (cờ tướng) */
  G.makeSearch = function ({ VAL, K, histBits, stalemate }) {
  const EXACT = 0, LOWER = 1, UPPER = 2;
  class Search {
    constructor() {
      const SIZE = 1 << 20; this.mask = SIZE - 1;
      this.tk = new Int32Array(SIZE); this.tm = new Int32Array(SIZE); this.ts = new Int32Array(SIZE);
      this.td = new Int8Array(SIZE).fill(-1); this.tf = new Int8Array(SIZE);
      this.hist = new Int32Array(1 << histBits); this.killers = new Int32Array(MAXPLY * 2);
      this.pv = []; for (let i = 0; i < MAXPLY + 1; i++) this.pv.push(new Int32Array(MAXPLY + 1));
      this.pvLen = new Int32Array(MAXPLY + 1);
    }
    ttStore(pos, d, s, f, m, ply) {
      const i = pos.h1 & this.mask;
      if (this.tk[i] === pos.h2 && this.td[i] > d && f !== EXACT) return;
      if (s > MATE - 500) s += ply; else if (s < -MATE + 500) s -= ply;
      this.tk[i] = pos.h2; this.td[i] = d; this.ts[i] = s; this.tf[i] = f; this.tm[i] = m;
    }
    order(pos, moves, ttm, ply) {
      const b = pos.b, sc = new Array(moves.length);
      const k1 = this.killers[ply * 2], k2 = this.killers[ply * 2 + 1];
      for (let i = 0; i < moves.length; i++) {
        const m = moves[i], q = b[(m >> 7) & 127];
        if (m === ttm) sc[i] = 1e7;
        else if (q) { const a = b[m & 127]; sc[i] = 1e6 + VAL[q > 0 ? q : -q] * 10 - VAL[a > 0 ? a : -a] / 10 + ((q === K || q === -K) ? 1e5 : 0); }
        else if (m >> 14) sc[i] = 9.5e5; // phong cấp
        else if (m === k1) sc[i] = 9e5;
        else if (m === k2) sc[i] = 8e5;
        else sc[i] = this.hist[m];
      }
      return sc;
    }
    tick() {
      if ((++this.nodes & 2047) === 0 && Date.now() > this.deadline) this.stop = true;
      return this.stop;
    }
    copyPv(ply, m) {
      const dst = this.pv[ply], src = this.pv[ply + 1];
      dst[ply] = m;
      const n = this.pvLen[ply + 1];
      for (let k = ply + 1; k < n; k++) dst[k] = src[k];
      this.pvLen[ply] = Math.max(n, ply + 1);
    }
    nm(d, a, b, ply, nullOk) {
      const pos = this.pos;
      this.pvLen[ply] = ply;
      if (this.tick()) return 0;
      if (ply > 0 && (pos.isRep() || (stalemate && pos.isDraw()))) return 0;
      if (ply >= MAXPLY - 1) return pos.evalSide();
      // cắt tỉa theo khoảng cách chiếu bí
      const ma = -MATE + ply, mb = MATE - ply - 1;
      if (a < ma) a = ma; if (b > mb) b = mb; if (a >= b) return a;
      const inC = pos.inCheck(pos.side);
      if (inC) d++;
      if (d <= 0) return this.qs(a, b, ply);
      const ti = pos.h1 & this.mask;
      let ttm = 0;
      if (this.tk[ti] === pos.h2 && this.td[ti] >= 0) {
        ttm = this.tm[ti];
        if (this.td[ti] >= d && ply > 0) {
          let s = this.ts[ti];
          if (s > MATE - 500) s -= ply; else if (s < -MATE + 500) s += ply;
          const f = this.tf[ti];
          if (f === EXACT || (f === LOWER && s >= b) || (f === UPPER && s <= a)) return s;
        }
      }
      if (nullOk && !inC && d >= 3 && b < MATE - 500 && b - a === 1 && pos.hasBig(pos.side) && pos.evalSide() >= b) {
        pos.makeNull();
        const s = -this.nm(d - 3, -b, -b + 1, ply + 1, false);
        pos.unmakeNull();
        if (this.stop) return 0;
        if (s >= b) return b;
      }
      const moves = pos.gen(false), sc = this.order(pos, moves, ttm, ply);
      const me = pos.side, a0 = a;
      let best = -INF, bestM = 0, legal = 0;
      for (let i = 0; i < moves.length; i++) {
        let bi = i;
        for (let j = i + 1; j < moves.length; j++) if (sc[j] > sc[bi]) bi = j;
        if (bi !== i) { let x = moves[i]; moves[i] = moves[bi]; moves[bi] = x; x = sc[i]; sc[i] = sc[bi]; sc[bi] = x; }
        const m = moves[i], isCap = pos.b[(m >> 7) & 127] !== 0 || m >> 14 !== 0;
        pos.make(m);
        if (pos.inCheck(me)) { pos.unmake(); continue; }
        legal++;
        let s;
        if (legal === 1) s = -this.nm(d - 1, -b, -a, ply + 1, true);
        else {
          let red = 0;
          if (d >= 3 && legal > 4 && !isCap && !inC && sc[i] < 8e5 && !pos.inCheck(pos.side)) red = legal > 12 && d >= 5 ? 2 : 1;
          s = -this.nm(d - 1 - red, -a - 1, -a, ply + 1, true);
          if (s > a && red) s = -this.nm(d - 1, -a - 1, -a, ply + 1, true);
          if (s > a && s < b) s = -this.nm(d - 1, -b, -a, ply + 1, true);
        }
        pos.unmake();
        if (this.stop) return 0;
        if (s > best) {
          best = s; bestM = m;
          if (s > a) {
            a = s; this.copyPv(ply, m);
            if (a >= b) {
              if (!isCap) {
                if (this.killers[ply * 2] !== m) { this.killers[ply * 2 + 1] = this.killers[ply * 2]; this.killers[ply * 2] = m; }
                this.hist[m] += d * d;
              }
              break;
            }
          }
        }
      }
      if (legal === 0) return stalemate && !inC ? 0 : -MATE + ply;
      this.ttStore(pos, d, best, best <= a0 ? UPPER : best >= b ? LOWER : EXACT, bestM, ply);
      return best;
    }
    qs(a, b, ply) {
      const pos = this.pos;
      this.pvLen[ply] = ply;
      if (this.tick()) return 0;
      if (ply >= MAXPLY - 1) return pos.evalSide();
      const inC = pos.inCheck(pos.side);
      let best = -INF;
      if (!inC) {
        const st = pos.evalSide();
        if (st >= b) return st;
        if (st > a) a = st;
        best = st;
      }
      const moves = pos.gen(!inC), sc = this.order(pos, moves, 0, ply), me = pos.side;
      let legal = 0;
      for (let i = 0; i < moves.length; i++) {
        let bi = i;
        for (let j = i + 1; j < moves.length; j++) if (sc[j] > sc[bi]) bi = j;
        if (bi !== i) { let x = moves[i]; moves[i] = moves[bi]; moves[bi] = x; x = sc[i]; sc[i] = sc[bi]; sc[bi] = x; }
        const m = moves[i];
        pos.make(m);
        if (pos.inCheck(me)) { pos.unmake(); continue; }
        legal++;
        const s = -this.qs(-b, -a, ply + 1);
        pos.unmake();
        if (this.stop) return 0;
        if (s > best) {
          best = s;
          if (s > a) { a = s; this.copyPv(ply, m); if (a >= b) break; }
        }
      }
      if (inC && legal === 0) return -MATE + ply;
      return best;
    }
    // opts: timeMs, depth, multipv
    run(pos, opts) {
      opts = opts || {};
      this.pos = pos; this.nodes = 0; this.stop = false;
      const t0 = Date.now(), time = opts.timeMs || 1000, maxD = Math.min(opts.depth || 60, MAXPLY - 10), mpv = opts.multipv || 1;
      this.hist.fill(0); this.killers.fill(0);
      let root = pos.legalMoves().map((m) => ({ m, s: -INF, exact: false, pv: [m] }));
      if (!root.length) return { multi: [], all: [], depth: 0, nodes: 0, noMoves: true };
      // sắp xếp ban đầu: ăn quân giá trị cao trước
      const sc0 = this.order(pos, root.map((e) => e.m), 0, 0);
      root = root.map((e, i) => [e, sc0[i]]).sort((x, y) => y[1] - x[1]).map((x) => x[0]);
      let depth = 0;
      for (let d = 1; d <= maxD; d++) {
        this.deadline = d === 1 ? Infinity : t0 + time;
        const res = [], exacts = [];
        for (const e of root) {
          const thr = exacts.length >= mpv ? exacts[mpv - 1] : -INF;
          pos.make(e.m);
          let s;
          if (thr === -INF) s = -this.nm(d - 1, -INF, INF, 1, true);
          else {
            s = -this.nm(d - 1, -thr - 1, -thr, 1, true);
            if (s > thr && !this.stop) s = -this.nm(d - 1, -INF, -thr, 1, true);
          }
          pos.unmake();
          if (this.stop) break;
          const exact = s > thr;
          const pv = [e.m];
          for (let k = 1; k < this.pvLen[1]; k++) pv.push(this.pv[1][k]);
          res.push({ m: e.m, s, exact, pv: exact ? pv : e.pv });
          if (exact) { exacts.push(s); exacts.sort((x, y) => y - x); }
        }
        if (this.stop) break;
        res.sort((x, y) => (y.exact - x.exact) || (y.s - x.s));
        root = res; depth = d;
        const bs = root[0].s;
        if (bs > MATE - 500 && MATE - bs <= d) break;
        if (root.length === 1 && d >= 4) break;
        if (Date.now() - t0 > time * 0.5) break;
      }
      const multi = root.filter((e) => e.exact).slice(0, mpv).map((e) => ({ move: e.m, score: e.s, pv: e.pv }));
      return { multi, all: root.map((e) => ({ move: e.m, score: e.s, exact: e.exact })), depth, nodes: this.nodes, ms: Date.now() - t0 };
    }
  }
  return Search;
  };
  G.SEARCH = { MATE, INF };
})(typeof self !== 'undefined' ? self : globalThis);
