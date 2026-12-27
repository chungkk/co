/* Cờ vua: luật (nhập thành, bắt tốt qua đường, phong cấp), sinh nước, đánh giá, ký hiệu nước đi.
   Ô 0..63 = hàng * 8 + cột, hàng 0 là hàng 8 (phía Đen). Nước đi: ô đi | ô đến << 7 | quân phong cấp << 14. */
(function (G) {
  'use strict';
  const K = 1, Q = 2, R = 3, B = 4, N = 5, P = 6;
  const WHITE = 1, BLACK = -1;
  const VAL = [0, 0, 950, 500, 330, 320, 100];
  const START_FEN = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -';
  const FEN_MAP = { k: K, q: Q, r: R, b: B, n: N, p: P }, FEN_CH = ['', 'k', 'q', 'r', 'b', 'n', 'p'];
  const ORTH = [[-1, 0], [1, 0], [0, -1], [0, 1]], DIAG = [[-1, -1], [-1, 1], [1, -1], [1, 1]], ALL8 = ORTH.concat(DIAG);
  const KNIGHT = [[-2, -1], [-2, 1], [-1, -2], [-1, 2], [1, -2], [1, 2], [2, -1], [2, 1]];
  const inB = (r, c) => r >= 0 && r < 8 && c >= 0 && c < 8;
  // các đường đi tính sẵn cho từng ô
  const rays = (dirs) => Array.from({ length: 64 }, (_, s) => dirs.map(([dr, dc]) => { const o = []; let r = (s >> 3) + dr, c = (s & 7) + dc; while (inB(r, c)) { o.push(r * 8 + c); r += dr; c += dc; } return o; }).filter((x) => x.length));
  const steps = (dirs) => Array.from({ length: 64 }, (_, s) => dirs.map(([dr, dc]) => [(s >> 3) + dr, (s & 7) + dc]).filter(([r, c]) => inB(r, c)).map(([r, c]) => r * 8 + c));
  const RO = rays(ORTH), RD = rays(DIAG), RA = rays(ALL8), SN = steps(KNIGHT), SK = steps(ALL8);
  // ô bên Trắng/Đen có thể ăn bằng Tốt
  const PW = steps([[-1, -1], [-1, 1]]), PB = steps([[1, -1], [1, 1]]);

  // Bảng vị trí nhìn từ phía Trắng, hàng 0 là hàng 8: giữa ván và tàn cuộc
  const T = (s) => Int16Array.from(s.trim().split(/\s+/).map(Number));
  const PAWN_M = T(`0 0 0 0 0 0 0 0  50 50 50 50 50 50 50 50  12 14 22 32 32 22 14 12  4 6 12 28 28 10 6 4
    -2 0 6 24 24 0 0 -2  2 0 -4 4 4 -8 0 2  2 8 6 -18 -18 10 10 2  0 0 0 0 0 0 0 0`);
  const PAWN_E = T(`0 0 0 0 0 0 0 0  95 92 88 84 84 88 92 95  56 54 50 46 46 50 54 56  30 26 22 18 18 22 26 30
    14 12 8 6 6 8 12 14  6 6 4 6 6 4 6 6  6 6 8 8 8 6 6 6  0 0 0 0 0 0 0 0`);
  const KNIGHT_T = T(`-50 -36 -28 -26 -26 -28 -36 -50  -36 -16 2 4 4 2 -16 -36  -26 6 16 20 20 16 6 -26  -24 8 20 26 26 20 8 -24
    -26 4 16 22 22 16 4 -26  -30 4 12 14 14 14 4 -30  -40 -20 0 4 4 0 -20 -40  -52 -34 -30 -26 -26 -30 -34 -52`);
  const BISHOP_T = T(`-20 -10 -10 -10 -10 -10 -10 -20  -10 2 0 0 0 0 2 -10  -8 4 8 10 10 8 4 -8  -6 6 8 14 14 8 6 -6
    -4 4 14 14 14 14 4 -4  -4 12 12 12 12 12 12 -4  -8 16 4 6 6 4 16 -8  -20 -8 -14 -10 -10 -14 -8 -20`);
  const ROOK_T = T(`6 6 8 10 10 8 6 6  14 18 18 18 18 18 18 14  -4 0 2 4 4 2 0 -4  -6 0 0 2 2 0 0 -6
    -6 0 0 2 2 0 0 -6  -6 0 0 2 2 0 0 -6  -8 0 0 4 4 0 0 -8  -4 -4 2 10 10 6 -6 -6`);
  const QUEEN_T = T(`-16 -6 -4 0 0 -4 -6 -16  -10 -6 2 2 2 2 0 -8  -6 0 4 8 8 6 4 -4  -4 0 6 8 8 6 2 -4
    -4 0 6 8 8 6 0 -4  -8 4 4 4 4 4 2 -8  -10 0 6 4 4 2 0 -10  -18 -10 -8 2 -2 -10 -12 -20`);
  const KING_M = T(`-60 -60 -60 -70 -70 -60 -60 -60  -50 -50 -50 -60 -60 -50 -50 -50  -40 -40 -50 -60 -60 -50 -40 -40  -30 -40 -40 -50 -50 -40 -40 -30
    -20 -30 -40 -44 -44 -40 -30 -20  -8 -16 -22 -28 -28 -22 -16 -8  14 14 -6 -16 -16 -8 14 14  18 30 10 -4 0 4 32 18`);
  const KING_E = T(`-50 -34 -24 -18 -18 -24 -34 -50  -28 -10 4 8 8 4 -10 -28  -18 8 22 28 28 22 8 -18  -14 8 26 34 34 26 8 -14
    -16 4 22 32 32 22 4 -16  -20 0 12 20 20 12 0 -20  -30 -14 0 6 6 0 -14 -30  -52 -36 -26 -24 -24 -26 -36 -52`);
  const PM = [null, KING_M, QUEEN_T, ROOK_T, BISHOP_T, KNIGHT_T, PAWN_M], PE = [null, KING_E, QUEEN_T, ROOK_T, BISHOP_T, KNIGHT_T, PAWN_E];
  const PHASE = [0, 0, 4, 2, 1, 1, 0]; // tổng 24 lúc đầu ván
  const EVAL = [0, 0, 980, 500, 335, 325, 88], EVALE = [0, 0, 960, 530, 320, 300, 112];
  // điểm có dấu (dương = Trắng) của quân p ở ô sq, xếp theo (p + 6) * 64 + sq
  const SM = new Int16Array(13 * 64), SE = new Int16Array(13 * 64);
  for (let t = 1; t <= 6; t++) for (let s = 0; s < 64; s++) {
    SM[(6 + t) * 64 + s] = EVAL[t] + PM[t][s]; SE[(6 + t) * 64 + s] = EVALE[t] + PE[t][s];
    SM[(6 - t) * 64 + s] = -(EVAL[t] + PM[t][s ^ 56]); SE[(6 - t) * 64 + s] = -(EVALE[t] + PE[t][s ^ 56]);
  }

  function mulberry32(a) { return function () { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) | 0; }; }
  const rnd = mulberry32(20261227);
  const Z1 = new Int32Array(13 * 64), Z2 = new Int32Array(13 * 64), C1 = new Int32Array(16), C2 = new Int32Array(16), E1 = new Int32Array(8), E2 = new Int32Array(8);
  for (const [x, y] of [[Z1, Z2], [C1, C2], [E1, E2]]) for (let i = 0; i < x.length; i++) { x[i] = rnd(); y[i] = rnd(); }
  const ZS1 = rnd(), ZS2 = rnd();
  // quyền nhập thành còn lại khi có quân rời khỏi / bị ăn ở ô này
  const CMASK = new Uint8Array(64).fill(15);
  CMASK[60] = 12; CMASK[63] = 14; CMASK[56] = 13; CMASK[4] = 3; CMASK[7] = 11; CMASK[0] = 7;

  class Pos {
    constructor() {
      this.b = new Int8Array(64); this.side = WHITE;
      this.cr = 0; this.ep = -1; this.hm = 0;
      this.h1 = 0; this.h2 = 0; this.em = 0; this.ee = 0; this.ph = 0; this.np = 0; this.kR = -1; this.kB = -1;
      this.hs1 = []; this.hs2 = []; this.und = [];
    }
    static fromFen(fen) {
      const p = new Pos();
      const [bd, s, cr = '-', ep = '-', hm = '0'] = fen.trim().split(/\s+/);
      let r = 0, c = 0;
      for (const ch of bd) {
        if (ch === '/') { r++; c = 0; }
        else if (ch >= '1' && ch <= '8') c += +ch;
        else { const t = FEN_MAP[ch.toLowerCase()]; if (t && r < 8 && c < 8) p.b[r * 8 + c] = ch === ch.toLowerCase() ? -t : t; c++; }
      }
      p.side = s === 'b' ? BLACK : WHITE;
      // chỉ nhận quyền nhập thành khi Vua và Xe còn ở chỗ cũ
      const at = (sq, v) => p.b[sq] === v;
      if (cr.includes('K') && at(60, K) && at(63, R)) p.cr |= 1;
      if (cr.includes('Q') && at(60, K) && at(56, R)) p.cr |= 2;
      if (cr.includes('k') && at(4, -K) && at(7, -R)) p.cr |= 4;
      if (cr.includes('q') && at(4, -K) && at(0, -R)) p.cr |= 8;
      if (/^[a-h][36]$/.test(ep)) {
        const e = (8 - +ep[1]) * 8 + ep.charCodeAt(0) - 97, pawn = e + (p.side > 0 ? 8 : -8);
        if ((e >> 3) === (p.side > 0 ? 2 : 5) && !p.b[e] && p.b[pawn] === -p.side * P) p.ep = e;
      }
      p.hm = Math.max(0, parseInt(hm, 10) || 0);
      p.recompute();
      return p;
    }
    static start() { return Pos.fromFen(START_FEN); }
    // có Tốt nào của bên `side` ăn qua đường được ở ô e không (không có thì coi như không có quyền, để nhận đúng thế lặp lại)
    epUsable(e, side) { for (const f of side > 0 ? PB[e] : PW[e]) if (this.b[f] === side * P) return true; return false; }
    recompute() {
      this.h1 = 0; this.h2 = 0; this.em = 0; this.ee = 0; this.ph = 0; this.np = 0; this.kR = -1; this.kB = -1;
      for (let sq = 0; sq < 64; sq++) {
        const p = this.b[sq]; if (!p) continue;
        const i = (p + 6) * 64 + sq;
        this.h1 ^= Z1[i]; this.h2 ^= Z2[i]; this.em += SM[i]; this.ee += SE[i];
        this.ph += PHASE[p > 0 ? p : -p]; this.np++;
        if (p === K) this.kR = sq; else if (p === -K) this.kB = sq;
      }
      if (this.ep >= 0 && !this.epUsable(this.ep, this.side)) this.ep = -1;
      this.h1 ^= C1[this.cr]; this.h2 ^= C2[this.cr];
      if (this.ep >= 0) { this.h1 ^= E1[this.ep & 7]; this.h2 ^= E2[this.ep & 7]; }
      if (this.side === BLACK) { this.h1 ^= ZS1; this.h2 ^= ZS2; }
      this.hs1 = [this.h1]; this.hs2 = [this.h2]; this.und = [];
    }
    clone() {
      const p = new Pos();
      p.b.set(this.b);
      for (const k of ['side', 'cr', 'ep', 'hm', 'h1', 'h2', 'em', 'ee', 'ph', 'np', 'kR', 'kB']) p[k] = this[k];
      p.hs1 = this.hs1.slice(); p.hs2 = this.hs2.slice();
      return p;
    }
    historyPairs() { const out = []; for (let i = 0; i < this.hs1.length - 1; i++) out.push([this.hs1[i], this.hs2[i]]); return out; }
    setHistory(pairs) { this.hs1 = pairs.map((x) => x[0]).concat([this.h1]); this.hs2 = pairs.map((x) => x[1]).concat([this.h2]); }
    // 4 trường đầu của FEN: đủ xác định thế cờ, không đổi theo số nước đã đi
    toFen() {
      let s = '';
      for (let r = 0; r < 8; r++) {
        let e = 0;
        for (let c = 0; c < 8; c++) {
          const p = this.b[r * 8 + c];
          if (!p) { e++; continue; }
          if (e) { s += e; e = 0; }
          s += p > 0 ? FEN_CH[p].toUpperCase() : FEN_CH[-p];
        }
        if (e) s += e;
        if (r < 7) s += '/';
      }
      const c = (this.cr & 1 ? 'K' : '') + (this.cr & 2 ? 'Q' : '') + (this.cr & 4 ? 'k' : '') + (this.cr & 8 ? 'q' : '');
      return s + (this.side > 0 ? ' w ' : ' b ') + (c || '-') + ' ' + (this.ep >= 0 ? sqName(this.ep) : '-');
    }

    put(sq, p) { const i = (p + 6) * 64 + sq; this.b[sq] = p; this.h1 ^= Z1[i]; this.h2 ^= Z2[i]; this.em += SM[i]; this.ee += SE[i]; }
    take(sq, p) { const i = (p + 6) * 64 + sq; this.b[sq] = 0; this.h1 ^= Z1[i]; this.h2 ^= Z2[i]; this.em -= SM[i]; this.ee -= SE[i]; }
    make(m) {
      const f = m & 127, t = (m >> 7) & 127, pr = m >> 14, b = this.b, p = b[f], s = this.side, tp = p * s;
      let q = b[t], cs = t; // quân bị ăn và ô của nó
      if (tp === P && !q && (f & 7) !== (t & 7)) { cs = t + (s > 0 ? 8 : -8); q = b[cs]; }
      this.und.push(m, q, cs, this.h1, this.h2, this.em, this.ee, this.ph, this.cr, this.ep, this.hm);
      this.h1 ^= C1[this.cr]; this.h2 ^= C2[this.cr];
      if (this.ep >= 0) { this.h1 ^= E1[this.ep & 7]; this.h2 ^= E2[this.ep & 7]; }
      if (q) { this.take(cs, q); this.np--; this.ph -= PHASE[q > 0 ? q : -q]; }
      this.take(f, p);
      if (pr) { this.put(t, pr * s); this.ph += PHASE[pr]; } else this.put(t, p);
      if (tp === K) {
        if (s > 0) this.kR = t; else this.kB = t;
        if (t - f === 2) { this.take(t + 1, s * R); this.put(t - 1, s * R); }
        else if (f - t === 2) { this.take(t - 2, s * R); this.put(t + 1, s * R); }
      }
      this.cr &= CMASK[f] & CMASK[t];
      this.hm = q || tp === P ? 0 : this.hm + 1;
      this.side = -s; this.ep = -1;
      if (tp === P && (t - f === 16 || f - t === 16) && this.epUsable((f + t) >> 1, -s)) { this.ep = (f + t) >> 1; this.h1 ^= E1[this.ep & 7]; this.h2 ^= E2[this.ep & 7]; }
      this.h1 ^= C1[this.cr] ^ ZS1; this.h2 ^= C2[this.cr] ^ ZS2;
      this.hs1.push(this.h1); this.hs2.push(this.h2);
    }
    unmake() {
      const u = this.und, b = this.b;
      this.hm = u.pop(); this.ep = u.pop(); this.cr = u.pop(); this.ph = u.pop(); this.ee = u.pop(); this.em = u.pop(); this.h2 = u.pop(); this.h1 = u.pop();
      const cs = u.pop(), q = u.pop(), m = u.pop(), f = m & 127, t = (m >> 7) & 127;
      const s = (this.side = -this.side), p = m >> 14 ? s * P : b[t];
      b[t] = 0; b[f] = p;
      if (q) { b[cs] = q; this.np++; }
      if (p === s * K) {
        if (s > 0) this.kR = f; else this.kB = f;
        if (t - f === 2) { b[t - 1] = 0; b[t + 1] = s * R; }
        else if (f - t === 2) { b[t + 1] = 0; b[t - 2] = s * R; }
      }
      this.hs1.pop(); this.hs2.pop();
    }
    makeNull() {
      this.und.push(this.h1, this.h2, this.ep, this.hm);
      if (this.ep >= 0) { this.h1 ^= E1[this.ep & 7]; this.h2 ^= E2[this.ep & 7]; this.ep = -1; }
      this.side = -this.side; this.h1 ^= ZS1; this.h2 ^= ZS2; this.hm++;
      this.hs1.push(this.h1); this.hs2.push(this.h2);
    }
    unmakeNull() {
      const u = this.und;
      this.hm = u.pop(); this.ep = u.pop(); this.h2 = u.pop(); this.h1 = u.pop();
      this.side = -this.side; this.hs1.pop(); this.hs2.pop();
    }

    // Sinh nước giả hợp lệ (chưa kiểm tra tự để Vua bị chiếu). capOnly: nước ăn quân và phong Hậu
    gen(capOnly, side) {
      const b = this.b, s = side || this.side, out = [];
      const slide = (sq, lines) => {
        for (const line of lines) for (const t of line) {
          const q = b[t];
          if (q === 0) { if (!capOnly) out.push(sq | (t << 7)); }
          else { if (q * s < 0) out.push(sq | (t << 7)); break; }
        }
      };
      const step = (sq, list) => { for (const t of list) { const q = b[t]; if (q === 0 ? !capOnly : q * s < 0) out.push(sq | (t << 7)); } };
      const pawn = (f, t, cap) => {
        const r = t >> 3;
        if (r === 0 || r === 7) { out.push(f | (t << 7) | (Q << 14)); if (!capOnly || cap) for (const x of [N, R, B]) out.push(f | (t << 7) | (x << 14)); }
        else if (cap || !capOnly) out.push(f | (t << 7));
      };
      for (let sq = 0; sq < 64; sq++) {
        const p = b[sq] * s;
        if (p <= 0) continue;
        switch (p) {
          case N: step(sq, SN[sq]); break;
          case B: slide(sq, RD[sq]); break;
          case R: slide(sq, RO[sq]); break;
          case Q: slide(sq, RA[sq]); break;
          case K:
            step(sq, SK[sq]);
            if (!capOnly && s === this.side && this.cr & (s > 0 ? 3 : 12) && !this.attacked(sq, -s)) {
              if (this.cr & (s > 0 ? 1 : 4) && !b[sq + 1] && !b[sq + 2] && !this.attacked(sq + 1, -s)) out.push(sq | ((sq + 2) << 7));
              if (this.cr & (s > 0 ? 2 : 8) && !b[sq - 1] && !b[sq - 2] && !b[sq - 3] && !this.attacked(sq - 1, -s)) out.push(sq | ((sq - 2) << 7));
            }
            break;
          case P: {
            const d = s > 0 ? -8 : 8, t = sq + d;
            if (t < 0 || t > 63) break; // Tốt ở hàng cuối: chỉ có khi đang xếp thế cờ
            if (!b[t]) { pawn(sq, t, false); if (!capOnly && (sq >> 3) === (s > 0 ? 6 : 1) && !b[t + d]) out.push(sq | ((t + d) << 7)); }
            for (const x of s > 0 ? PW[sq] : PB[sq]) if (b[x] * s < 0) pawn(sq, x, true); else if (x === this.ep && s === this.side) out.push(sq | (x << 7));
          }
        }
      }
      return out;
    }
    // ô sq có bị bên `by` tấn công không
    attacked(sq, by) {
      const b = this.b;
      for (const f of by > 0 ? PB[sq] : PW[sq]) if (b[f] === by * P) return true;
      for (const f of SN[sq]) if (b[f] === by * N) return true;
      for (const f of SK[sq]) if (b[f] === by * K) return true;
      for (const line of RO[sq]) for (const f of line) { const p = b[f]; if (p) { if (p === by * R || p === by * Q) return true; break; } }
      for (const line of RD[sq]) for (const f of line) { const p = b[f]; if (p) { if (p === by * B || p === by * Q) return true; break; } }
      return false;
    }
    inCheck(side) { const k = side > 0 ? this.kR : this.kB; return k < 0 || this.attacked(k, -side); }
    legalMoves() {
      const out = [], me = this.side;
      for (const m of this.gen(false)) { this.make(m); if (!this.inCheck(me)) out.push(m); this.unmake(); }
      return out;
    }
    isLegal(m) { return this.legalMoves().includes(m); }
    givesCheck(m) { this.make(m); const r = this.inCheck(this.side); this.unmake(); return r; }
    isRep() {
      const n = this.hs1.length - 1, h1 = this.h1, h2 = this.h2;
      for (let i = n - 2, k = this.hm; i >= 0 && k > 0; i--, k--) if (this.hs1[i] === h1 && this.hs2[i] === h2) return true;
      return false;
    }
    repCount() {
      let n = 0;
      for (let i = 0; i < this.hs1.length; i++) if (this.hs1[i] === this.h1 && this.hs2[i] === this.h2) n++;
      return n;
    }
    // không bên nào còn đủ quân chiếu hết
    noMaterial() {
      if (this.np > 4) return false;
      const minor = [];
      for (let i = 0; i < 64; i++) { const p = this.b[i], t = p < 0 ? -p : p; if (!p || t === K) continue; if (t !== B && t !== N) return false; minor.push([p, i]); }
      if (minor.length < 2) return true;
      const col = (i) => ((i >> 3) + i) & 1;
      return minor.length === 2 && minor[0][0] === -minor[1][0] && Math.abs(minor[0][0]) === B && col(minor[0][1]) === col(minor[1][1]);
    }
    isDraw() { return this.hm >= 100 || this.noMaterial(); }
    outcome() {
      if (!this.legalMoves().length) return this.inCheck(this.side) ? { winner: -this.side, reason: 'mate' } : { winner: 0, reason: 'stalemate' };
      if (this.noMaterial()) return { winner: 0, reason: 'material' };
      if (this.repCount() >= 3) return { winner: 0, reason: 'repetition' };
      return this.hm >= 100 ? { winner: 0, reason: 'fifty' } : null;
    }
    hasBig(side) { const b = this.b; for (let i = 0; i < 64; i++) { const p = b[i] * side; if (p > K && p < P) return true; } return false; }
    evalSide() {
      const b = this.b, ph = this.ph > 24 ? 24 : this.ph;
      let v = 0, bw = 0, bb = 0;
      // cấu trúc Tốt: hàng xa nhất / gần nhất của Tốt mỗi bên trên từng cột
      const wMin = [9, 9, 9, 9, 9, 9, 9, 9, 9, 9], wMax = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1], bMin = wMin.slice(), bMax = wMax.slice();
      for (let i = 8; i < 56; i++) {
        const p = b[i], c = (i & 7) + 1, r = i >> 3;
        if (p === P) { if (wMax[c] >= 0) v -= 12; if (r < wMin[c]) wMin[c] = r; if (r > wMax[c]) wMax[c] = r; }
        else if (p === -P) { if (bMax[c] >= 0) v += 12; if (r < bMin[c]) bMin[c] = r; if (r > bMax[c]) bMax[c] = r; }
      }
      const eg = 24 - ph;
      for (let i = 0; i < 64; i++) {
        const p = b[i]; if (!p) continue;
        const c = (i & 7) + 1, r = i >> 3;
        if (p === P) {
          if (wMax[c - 1] < 0 && wMax[c + 1] < 0) v -= 12;
          if (bMin[c] > r && bMin[c - 1] >= r && bMin[c + 1] >= r) v += PASS[7 - r] * (12 + eg) / 24 | 0;
        } else if (p === -P) {
          if (bMax[c - 1] < 0 && bMax[c + 1] < 0) v += 12;
          if (wMax[c] < r && wMax[c - 1] <= r && wMax[c + 1] <= r) v -= PASS[r] * (12 + eg) / 24 | 0;
        } else if (p === B) bw++; else if (p === -B) bb++;
        else if (p === R) { if (wMax[c] < 0) v += bMax[c] < 0 ? 22 : 11; }
        else if (p === -R) { if (bMax[c] < 0) v -= wMax[c] < 0 ? 22 : 11; }
        else if (p === K && ph > 8) v -= shield(wMax, c, 6) * ph / 24 | 0;
        else if (p === -K && ph > 8) v += shield(bMin, c, 1) * ph / 24 | 0;
      }
      if (bw > 1) v += 32; if (bb > 1) v -= 32;
      v += ((this.em * ph + this.ee * eg) / 24) | 0;
      // đối phương gần như chỉ còn Vua: dồn Vua ra góc và áp sát
      if (ph <= 10 && (v > 350 || v < -350)) {
        const lose = v > 0 ? this.kB : this.kR, win = v > 0 ? this.kR : this.kB;
        const lr = lose >> 3, lc = lose & 7, d = Math.abs(lr - (win >> 3)) + Math.abs(lc - (win & 7));
        const edge = Math.max(3 - lr, lr - 4) + Math.max(3 - lc, lc - 4);
        v += (v > 0 ? 1 : -1) * (edge * 10 + (14 - d) * 4);
      }
      return this.side * v + 10;
    }

    // Ký hiệu đại số ngắn. style 'vn': V H X T M (Mf3, 0-0); mặc định quốc tế: K Q R B N (Nf3, O-O)
    san(m, vn) {
      const f = m & 127, t = (m >> 7) & 127, pr = m >> 14, p = this.b[f];
      if (!p) return '?';
      const tp = p > 0 ? p : -p, L = vn ? 'ĐVHXTM' : ' KQRBN';
      let s;
      if (tp === K && Math.abs(t - f) === 2 && (t >> 3) === (f >> 3)) { s = vn ? '0-0' : 'O-O'; if (t < f) s += vn ? '-0' : '-O'; }
      else {
        const cap = this.b[t] !== 0 || (tp === P && (f & 7) !== (t & 7));
        if (tp === P) s = (cap ? sqName(f)[0] + 'x' : '') + sqName(t) + (pr ? '=' + L[pr] : '');
        else {
          const same = this.legalMoves().filter((x) => (x & 127) !== f && ((x >> 7) & 127) === t && this.b[x & 127] === p).map((x) => x & 127);
          let d = '';
          if (same.length) d = same.every((x) => (x & 7) !== (f & 7)) ? sqName(f)[0] : same.every((x) => x >> 3 !== f >> 3) ? sqName(f)[1] : sqName(f);
          s = L[tp] + d + (cap ? 'x' : '') + sqName(t);
        }
      }
      this.make(m);
      if (this.inCheck(this.side)) s += this.legalMoves().length ? '+' : '#';
      this.unmake();
      return s;
    }
    moveName(m) { return this.san(m, !CV.intl); }
    // quân bị nước m ăn, kể cả bắt Tốt qua đường (0 = không ăn)
    captured(m) { const t = (m >> 7) & 127; return this.b[t] || (t === this.ep && this.b[m & 127] === this.side * P ? -this.side * P : 0); }
    moveKey(m) { return this.san(m, false); }
    fromUci(u) {
      if (!/^[a-h][1-8][a-h][1-8][nbrq]?$/.test(u)) return 0;
      const sq = (i) => (8 - +u[i + 1]) * 8 + (u.charCodeAt(i) - 97), m = sq(0) | (sq(2) << 7) | ((FEN_MAP[u[4]] || 0) << 14);
      return this.isLegal(m) ? m : 0;
    }
  }
  const PASS = [0, 6, 12, 24, 46, 80, 130, 0]; // theo số hàng đã tiến
  // che chắn trước Vua: thiếu Tốt ở cột của Vua và hai cột bên thì trừ điểm
  function shield(far, c, home) { let d = 0; for (let x = c - 1; x <= c + 1; x++) { if (x < 1 || x > 8) continue; const r = far[x]; if (r < 0 || r > 8) d += 16; else if (r !== home) d += Math.abs(r - home) === 1 ? 5 : 11; } return d; }
  const sqName = (s) => 'abcdefgh'[s & 7] + (8 - (s >> 3));
  const PIECE_NAME = ['', 'Vua', 'Hậu', 'Xe', 'Tượng', 'Mã', 'Tốt'];

  if (!G.makeSearch && typeof require === 'function') require('./search.js');
  const { MATE, INF } = G.SEARCH;
  const Search = G.makeSearch({ VAL, K, histBits: 17, stalemate: true });
  // intl: hiện nước đi theo ký hiệu quốc tế
  const CV = { K, Q, R, B, N, P, RED: WHITE, WHITE, BLACK, VAL, MATE, INF, START_FEN, PIECE_NAME, Pos, Search, sqName, intl: false };
  G.CV = CV;
})(typeof self !== 'undefined' ? self : globalThis);
