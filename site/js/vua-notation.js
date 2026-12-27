/* Cờ vua: đọc FEN, PGN và biên bản người dùng dán vào.
   Nhận ký hiệu quốc tế (Nf3, O-O, exd5, e8=Q), ký hiệu Việt (Mf3, V H X T M, 0-0), cờ hình (♘f3) và UCI (g1f3).
   Chú thích {…}, biến phụ (…), dấu !?, thời gian, kết quả đều được bỏ qua. */
(function (G) {
  'use strict';
  const { Pos, START_FEN } = G.CV;

  const FEN_RE = /(?:[rnbqkpRNBQKP1-8]{1,8}\/){7}[rnbqkpRNBQKP1-8]{1,8}(?:\s+[wb](?:\s+(?:-|[KQkq]{1,4})(?:\s+(?:-|[a-h][36]))?)?(?:\s+\d+\s+\d+)?)?/;
  function checkFen(fen) {
    const [bd, s = 'w'] = String(fen).trim().split(/\s+/), rows = bd.split('/');
    if (rows.length !== 8) return 'FEN phải có 8 hàng.';
    let w = 0, b = 0;
    for (let i = 0; i < 8; i++) {
      let n = 0;
      for (const ch of rows[i]) {
        if (/[1-8]/.test(ch)) n += +ch; else if (/[kqrbnp]/i.test(ch)) n++; else return 'FEN có ký tự lạ: ' + ch;
        if (ch === 'K') w++; if (ch === 'k') b++;
        if ((i === 0 || i === 7) && /p/i.test(ch)) return 'Tốt không thể đứng ở hàng 1 hoặc hàng 8.';
      }
      if (n !== 8) return 'Mỗi hàng của FEN phải có đúng 8 ô.';
    }
    if (w !== 1 || b !== 1) return 'Thế cờ phải có đúng một Vua mỗi bên.';
    if (s !== 'w' && s !== 'b') return 'FEN thiếu bên tới lượt (w hoặc b).';
    const p = Pos.fromFen(fen);
    if (p.inCheck(-p.side)) return 'Bên vừa đi đang bị chiếu: thế cờ không hợp lệ.';
    return null;
  }
  // Thế cờ tự xếp: thêm số lượng quân (mỗi quân phong cấp mất một Tốt), để máy chủ engine không gặp thế cờ vô lý
  function checkSetup(fen) {
    const err = checkFen(fen); if (err) return err;
    const bd = fen.trim().split(/\s+/)[0];
    for (const [name, up] of [['Trắng', true], ['Đen', false]]) {
      const n = (c) => bd.split(up ? c.toUpperCase() : c).length - 1;
      if (n('p') > 8) return name + ' có quá 8 Tốt.';
      const extra = Math.max(0, n('q') - 1) + Math.max(0, n('r') - 2) + Math.max(0, n('b') - 2) + Math.max(0, n('n') - 2);
      if (extra > 8 - n('p')) return name + ' có quá nhiều quân: mỗi quân phong cấp phải mất một Tốt.';
    }
    return null;
  }

  // bỏ chú thích và biến phụ lồng nhau
  function strip(t) {
    t = t.replace(/\{[^}]*\}/g, ' ').replace(/;[^\n]*/g, ' ').replace(/^%.*$/gm, ' ');
    let out = '', d = 0;
    for (const ch of t) { if (ch === '(') d++; else if (ch === ')') d = Math.max(0, d - 1); else if (!d) out += ch; }
    return out.replace(/\$\d+/g, ' ');
  }
  const FIG = { '♔': 'K', '♚': 'K', '♕': 'Q', '♛': 'Q', '♖': 'R', '♜': 'R', '♗': 'B', '♝': 'B', '♘': 'N', '♞': 'N', '♙': '', '♟': '' };
  const VN = { V: 'K', H: 'Q', X: 'R', T: 'B', M: 'N', 'Đ': 'P' };
  const TOK = /^(?:[KQRBN]?[a-h]?[1-8]?[x:-]?[a-h][1-8](?:=?[QRBN])?|O-O(?:-O)?|[a-h][1-8][a-h][1-8][qrbn]?)$/;
  function tokens(text, vn) {
    const out = [];
    for (let w of text.replace(/[\uFE0E\uFE0F]/g, '').replace(/[♔-♟]/g, (c) => FIG[c]).split(/\s+/)) {
      w = w.replace(/^\d+\s*\.+/, '').replace(/^\.+/, '');
      if (!w || /^\d+\.*$/.test(w) || /^(1-0|0-1|1\/2-1\/2|½-½|\*|e\.?p\.?)$/i.test(w)) continue;
      w = w.replace(/[+#!?†‡]+$/g, '').replace(/^0-0-0$|^o-o-o$/i, 'O-O-O').replace(/^0-0$|^o-o$/i, 'O-O');
      if (vn) w = w.replace(/[VHXTMĐ]/g, (c) => VN[c]);
      if (TOK.test(w)) out.push(w); else if (out.length || /[a-h][1-8]/.test(w)) out.push(null);
    }
    while (out.length && out[out.length - 1] === null) out.pop();
    return out;
  }
  // so một ký hiệu với các nước hợp lệ (bỏ qua dấu x, =, và phân biệt thừa/thiếu nếu chỉ còn một nước)
  function find(p, w) {
    const u = p.fromUci(w); if (u) return u;
    const legal = p.legalMoves(), bare = (s) => s.replace(/[+#x:=-]/g, '');
    if (w[0] === 'O') return legal.find((m) => p.moveKey(m).replace(/[+#]/, '') === w);
    const exact = legal.find((m) => bare(p.moveKey(m)) === bare(w)); if (exact !== undefined) return exact;
    const x = bare(w).match(/^([KQRBN]?)([a-h]?)([1-8]?)([a-h][1-8])([QRBN]?)$/); if (!x) return undefined;
    const sq = (m) => G.CV.sqName(m), c = legal.filter((m) => {
      const k = Math.abs(p.b[m & 127]), f = sq(m & 127);
      return k === (x[1] ? ' KQRBN'.indexOf(x[1]) : 6) && sq((m >> 7) & 127) === x[4] && (!x[2] || f[0] === x[2]) && (!x[3] || f[1] === x[3]) && (m >> 14 ? m >> 14 === (x[5] ? ' KQRBN'.indexOf(x[5]) : 2) : !x[5]);
    });
    return c.length === 1 ? c[0] : undefined;
  }
  function replay(start, toks) {
    const p = start.clone(), moves = [];
    for (const w of toks) {
      const m = w ? find(p, w) : undefined;
      if (m === undefined) return { moves, bad: moves.length };
      moves.push(m); p.make(m);
    }
    return { moves };
  }

  /* Đọc văn bản: trả về { fen, moves, err, notation }. fen null = thế ban đầu. PGN nhiều ván: chỉ lấy ván đầu. */
  function parse(text) {
    text = String(text || '').replace(/\r/g, '');
    let fen = null, rest = text;
    const fm = text.match(FEN_RE);
    if (fm) {
      fen = fm[0].trim(); if (!/\s[wb]/.test(fen)) fen += ' w';
      const err = checkFen(fen); if (err) return { err };
      fen = Pos.fromFen(fen).toFen(); if (fen === START_FEN) fen = null;
      rest = text.slice(0, fm.index) + ' ' + text.slice(fm.index + fm[0].length);
    }
    // PGN: bỏ các dòng [Tên "…"]; sang ván thứ hai thì dừng
    if (/^\s*\[\w+\s+"/m.test(rest)) {
      const body = rest.split(/\n(?=\s*\[Event\s+")/).filter((g) => /\[\w+\s+"/.test(g))[0];
      rest = body.replace(/^\s*\[\w+\s+"[^\n]*\]\s*$/gm, ' ');
    }
    rest = strip(rest);
    const start = fen ? Pos.fromFen(fen) : Pos.start();
    let best = null;
    for (const [name, vn] of [['san', false], ['vn', true]]) {
      const toks = tokens(rest, vn); if (!toks.length) continue;
      const r = replay(start, toks), score = r.moves.length - (r.bad !== undefined ? 0.5 : 0);
      if (!best || score > best.score) best = { name, toks, r, score };
    }
    if (!best) return fm ? { fen, moves: [] } : { err: 'Không đọc được thế cờ hay nước đi nào. Hãy dán FEN, PGN hoặc biên bản như "1. e4 e5 2. Nf3 Nc6…" hay "1. e4 e5 2. Mf3 Mc6…".' };
    const out = { fen, moves: best.r.moves, notation: best.name };
    if (best.r.bad !== undefined) out.warn = 'Chỉ đọc được ' + best.r.moves.length + '/' + best.toks.length + ' nước: nước thứ ' + (best.r.bad + 1) + ' không hợp lệ ở thế cờ đó.';
    return out;
  }
  G.NotationVua = { parse, checkFen, checkSetup, tokens, replay, strip };
})(typeof self !== 'undefined' ? self : globalThis);
