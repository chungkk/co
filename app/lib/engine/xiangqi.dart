// ignore_for_file: constant_identifier_names, non_constant_identifier_names
// Cờ tướng: luật, sinh nước, đánh giá, ký hiệu nước đi.
// Port 1-1 từ site/js/engine.js. Hash Zobrist phải khớp bản JS từng bit
// vì sách khai cuộc (book.json) dùng hash làm khóa.
import 'dart:typed_data';

import 'engine.dart';

const int A = 2, B = 3, N = 4, R = 5, C = 6, P = 7;
const List<int> VAL = [0, 0, 200, 200, 400, 900, 450, 100];
const String START_FEN = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
const List<String> PIECE_NAME = ['', 'Tướng', 'Sĩ', 'Tượng', 'Mã', 'Xe', 'Pháo', 'Tốt'];

const _ORTH = [
  [-1, 0],
  [1, 0],
  [0, -1],
  [0, 1],
];
const _DIAG = [
  [-1, -1],
  [-1, 1],
  [1, -1],
  [1, 1],
];
// Mã: chân mã (lr, lc) và hai đích
const _NLEG = [
  [-1, 0, -2, -1, -2, 1],
  [1, 0, 2, -1, 2, 1],
  [0, -1, -1, -2, 1, -2],
  [0, 1, -1, 2, 1, 2],
];
const _FEN_MAP = {'k': K, 'a': A, 'b': B, 'e': B, 'n': N, 'h': N, 'r': R, 'c': C, 'p': P};
const _FEN_CH = ['', 'k', 'a', 'b', 'n', 'r', 'c', 'p'];

bool _inB(int r, int c) => r >= 0 && r < 10 && c >= 0 && c < 9;
bool _inPalace(int r, int c, int s) => c >= 3 && c <= 5 && (s > 0 ? r >= 7 && r <= 9 : r >= 0 && r <= 2);

Int16List _t(List<List<int>> rows) {
  final a = Int16List(90);
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < 9; c++) {
      a[r * 9 + c] = rows[r][c];
    }
  }
  return a;
}

const _z9 = [0, 0, 0, 0, 0, 0, 0, 0, 0];
final List<Int16List?> _PST = [
  null,
  _t([
    _z9,
    _z9,
    _z9,
    _z9,
    _z9,
    _z9,
    _z9,
    [0, 0, 0, -20, -20, -20, 0, 0, 0],
    [0, 0, 0, -10, -10, -10, 0, 0, 0],
    [0, 0, 0, 0, 4, 0, 0, 0, 0],
  ]),
  _t([
    _z9,
    _z9,
    _z9,
    _z9,
    _z9,
    _z9,
    _z9,
    [0, 0, 0, -2, 0, -2, 0, 0, 0],
    [0, 0, 0, 0, 6, 0, 0, 0, 0],
    _z9,
  ]),
  _t([
    _z9,
    _z9,
    _z9,
    _z9,
    _z9,
    [0, 0, -2, 0, 0, 0, -2, 0, 0],
    _z9,
    [-4, 0, 0, 0, 6, 0, 0, 0, -4],
    _z9,
    _z9,
  ]),
  _t([
    [4, 8, 16, 12, 4, 12, 16, 8, 4],
    [4, 10, 28, 16, 8, 16, 28, 10, 4],
    [12, 14, 16, 20, 18, 20, 16, 14, 12],
    [8, 24, 18, 24, 20, 24, 18, 24, 8],
    [6, 16, 14, 18, 16, 18, 14, 16, 6],
    [4, 12, 16, 14, 12, 14, 16, 12, 4],
    [2, 6, 8, 6, 10, 6, 8, 6, 2],
    [4, 2, 8, 8, 4, 8, 8, 2, 4],
    [0, 2, 4, 4, -2, 4, 4, 2, 0],
    [0, -10, 0, 0, 0, 0, 0, -10, 0],
  ]),
  _t([
    [14, 14, 12, 18, 16, 18, 12, 14, 14],
    [16, 20, 18, 24, 26, 24, 18, 20, 16],
    [12, 12, 12, 18, 18, 18, 12, 12, 12],
    [12, 18, 16, 22, 22, 22, 16, 18, 12],
    [12, 14, 12, 18, 18, 18, 12, 14, 12],
    [12, 16, 14, 20, 20, 20, 14, 16, 12],
    [6, 10, 8, 14, 14, 14, 8, 10, 6],
    [4, 8, 6, 14, 12, 14, 6, 8, 4],
    [8, 4, 8, 16, 8, 16, 8, 4, 8],
    [-6, 6, 4, 12, 0, 12, 4, 6, -6],
  ]),
  _t([
    [6, 4, 0, -10, -12, -10, 0, 4, 6],
    [2, 2, 0, -4, -14, -4, 0, 2, 2],
    [2, 2, 0, -10, -8, -10, 0, 2, 2],
    [0, 0, -2, 4, 10, 4, -2, 0, 0],
    [0, 0, 0, 2, 8, 2, 0, 0, 0],
    [-2, 0, 4, 2, 6, 2, 4, 0, -2],
    [0, 0, 0, 2, 4, 2, 0, 0, 0],
    [4, 0, 4, 6, 16, 6, 4, 0, 4],
    [0, 2, 4, 6, 6, 6, 4, 2, 0],
    [0, 0, 2, 6, 6, 6, 2, 0, 0],
  ]),
  _t([
    [0, 3, 6, 9, 12, 9, 6, 3, 0],
    [18, 36, 56, 80, 120, 80, 56, 36, 18],
    [14, 26, 42, 60, 80, 60, 42, 26, 14],
    [10, 20, 30, 34, 40, 34, 30, 20, 10],
    [6, 12, 18, 18, 20, 18, 18, 12, 6],
    [2, 0, 8, 0, 8, 0, 8, 0, 2],
    [0, 0, -2, 0, 4, 0, -2, 0, 0],
    _z9,
    _z9,
    _z9,
  ]),
];

int _pieceScore(int p, int sq) {
  final t = p > 0 ? p : -p;
  var idx = sq;
  if (p < 0) {
    final r = sq ~/ 9;
    idx = (9 - r) * 9 + (sq - r * 9);
  }
  return VAL[t] + _PST[t]![idx];
}

// ---- Zobrist giống JS (mulberry32, seed cố định), số nguyên 32 bit có dấu ----
final _Z = _initZobrist();
final Int32List _Z1 = _Z.$1, _Z2 = _Z.$2;
final int _ZS1 = _Z.$3, _ZS2 = _Z.$4;

(Int32List, Int32List, int, int) _initZobrist() {
  final rnd = mulberry32(20261108);
  final z1 = Int32List(14 * 90), z2 = Int32List(14 * 90);
  for (var i = 0; i < z1.length; i++) {
    z1[i] = rnd();
    z2[i] = rnd();
  }
  final s1 = rnd(), s2 = rnd();
  return (z1, z2, s1, s2);
}

int _zi(int p) => p > 0 ? p - 1 : 6 - p;

class XqRules extends Rules {
  const XqRules();
  @override
  String get id => 'tuong';
  @override
  int get rows => 10;
  @override
  int get cols => 9;
  @override
  int get pawn => P;
  @override
  List<int> get val => VAL;
  @override
  List<String> get pieceName => PIECE_NAME;
  @override
  int get histBits => 14;
  @override
  bool get stalemateDraw => false;
  @override
  double get remoteScale => 1.2;
  @override
  String get startFen => START_FEN;
  @override
  Pos fromFen(String fen) => XqPos.fromFen(fen);
}

class XqPos extends Pos {
  int ev = 0;
  final List<int> _und = [];

  XqPos() : super.base(90);

  factory XqPos.fromFen(String fen) {
    final p = XqPos();
    final parts = fen.trim().split(RegExp(r'\s+'));
    final bd = parts[0];
    final s = parts.length > 1 ? parts[1] : 'w';
    var r = 0, c = 0;
    for (final ch in bd.split('')) {
      if (ch == '/') {
        r++;
        c = 0;
      } else if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        c += int.parse(ch);
      } else {
        final t = _FEN_MAP[ch.toLowerCase()]!;
        p.b[r * 9 + c] = ch == ch.toLowerCase() ? -t : t;
        c++;
      }
    }
    p.side = s == 'b' ? BLACK : RED;
    p.recompute();
    return p;
  }

  @override
  void recompute() {
    h1 = 0;
    h2 = 0;
    ev = 0;
    for (var sq = 0; sq < 90; sq++) {
      final p = b[sq];
      if (p == 0) continue;
      h1 ^= _Z1[_zi(p) * 90 + sq];
      h2 ^= _Z2[_zi(p) * 90 + sq];
      ev += (p > 0 ? 1 : -1) * _pieceScore(p, sq);
      if (p == K) {
        kR = sq;
      } else if (p == -K) {
        kB = sq;
      }
    }
    if (side == BLACK) {
      h1 ^= _ZS1;
      h2 ^= _ZS2;
    }
    hs1 = [h1];
    hs2 = [h2];
    _und.clear();
  }

  @override
  XqPos clone() {
    final p = XqPos();
    p.b.setAll(0, b);
    p.side = side;
    p.h1 = h1;
    p.h2 = h2;
    p.ev = ev;
    p.kR = kR;
    p.kB = kB;
    p.hs1 = List.of(hs1);
    p.hs2 = List.of(hs2);
    return p;
  }

  @override
  String toFen() {
    final sb = StringBuffer();
    for (var r = 0; r < 10; r++) {
      var e = 0;
      for (var c = 0; c < 9; c++) {
        final p = b[r * 9 + c];
        if (p == 0) {
          e++;
          continue;
        }
        if (e > 0) {
          sb.write(e);
          e = 0;
        }
        final ch = _FEN_CH[p > 0 ? p : -p];
        sb.write(p > 0 ? ch.toUpperCase() : ch);
      }
      if (e > 0) sb.write(e);
      if (r < 9) sb.write('/');
    }
    sb.write(side == RED ? ' w' : ' b');
    return sb.toString();
  }

  @override
  void make(int m) {
    final f = m & 127, t = m >> 7, p = b[f], q = b[t];
    _und
      ..add(m)
      ..add(q)
      ..add(h1)
      ..add(h2)
      ..add(ev);
    final zp = _zi(p) * 90;
    h1 ^= _Z1[zp + f] ^ _Z1[zp + t];
    h2 ^= _Z2[zp + f] ^ _Z2[zp + t];
    ev += (p > 0 ? 1 : -1) * (_pieceScore(p, t) - _pieceScore(p, f));
    if (q != 0) {
      final zq = _zi(q) * 90 + t;
      h1 ^= _Z1[zq];
      h2 ^= _Z2[zq];
      ev -= (q > 0 ? 1 : -1) * _pieceScore(q, t);
    }
    b[t] = p;
    b[f] = 0;
    if (p == K) {
      kR = t;
    } else if (p == -K) {
      kB = t;
    }
    side = -side;
    h1 ^= _ZS1;
    h2 ^= _ZS2;
    hs1.add(h1);
    hs2.add(h2);
  }

  @override
  void unmake() {
    final u = _und;
    final evv = u.removeLast(), hh2 = u.removeLast(), hh1 = u.removeLast(), q = u.removeLast(), m = u.removeLast();
    final f = m & 127, t = m >> 7, p = b[t];
    b[f] = p;
    b[t] = q;
    if (p == K) {
      kR = f;
    } else if (p == -K) {
      kB = f;
    }
    side = -side;
    h1 = hh1;
    h2 = hh2;
    ev = evv;
    hs1.removeLast();
    hs2.removeLast();
  }

  @override
  void makeNull() {
    _und
      ..add(0)
      ..add(0)
      ..add(h1)
      ..add(h2)
      ..add(ev);
    side = -side;
    h1 ^= _ZS1;
    h2 ^= _ZS2;
    hs1.add(h1);
    hs2.add(h2);
  }

  @override
  void unmakeNull() {
    final u = _und;
    ev = u.removeLast();
    h2 = u.removeLast();
    h1 = u.removeLast();
    u.removeLast();
    u.removeLast();
    side = -side;
    hs1.removeLast();
    hs2.removeLast();
  }

  /// Sinh nước giả hợp lệ (chưa kiểm tra tự để Tướng bị chiếu)
  @override
  List<int> gen(bool capOnly, [int? sideArg]) {
    final s = sideArg ?? side;
    final out = <int>[];
    void add(int f, int t) {
      final q = b[t];
      if (q == 0) {
        if (!capOnly) out.add(f | (t << 7));
      } else if ((q > 0) != (s > 0)) {
        out.add(f | (t << 7));
      }
    }

    for (var sq = 0; sq < 90; sq++) {
      final p = b[sq];
      if (p == 0 || (p > 0) != (s > 0)) continue;
      final t = p > 0 ? p : -p, r = sq ~/ 9, c = sq - (sq ~/ 9) * 9;
      switch (t) {
        case K:
          for (final d in _ORTH) {
            final nr = r + d[0], nc = c + d[1];
            if (_inPalace(nr, nc, s)) add(sq, nr * 9 + nc);
          }
          break;
        case A:
          for (final d in _DIAG) {
            final nr = r + d[0], nc = c + d[1];
            if (_inPalace(nr, nc, s)) add(sq, nr * 9 + nc);
          }
          break;
        case B:
          for (final d in _DIAG) {
            final nr = r + 2 * d[0], nc = c + 2 * d[1];
            if (!_inB(nr, nc) || (s > 0 ? nr < 5 : nr > 4)) continue;
            if (b[(r + d[0]) * 9 + c + d[1]] == 0) add(sq, nr * 9 + nc);
          }
          break;
        case N:
          for (final l in _NLEG) {
            final ar = r + l[0], ac = c + l[1];
            if (!_inB(ar, ac) || b[ar * 9 + ac] != 0) continue;
            for (var k = 2; k < 6; k += 2) {
              final nr = r + l[k], nc = c + l[k + 1];
              if (_inB(nr, nc)) add(sq, nr * 9 + nc);
            }
          }
          break;
        case R:
          for (final d in _ORTH) {
            var nr = r + d[0], nc = c + d[1];
            while (_inB(nr, nc)) {
              final q = b[nr * 9 + nc];
              if (q == 0) {
                if (!capOnly) out.add(sq | ((nr * 9 + nc) << 7));
              } else {
                if ((q > 0) != (s > 0)) out.add(sq | ((nr * 9 + nc) << 7));
                break;
              }
              nr += d[0];
              nc += d[1];
            }
          }
          break;
        case C:
          for (final d in _ORTH) {
            var nr = r + d[0], nc = c + d[1];
            var screen = false;
            while (_inB(nr, nc)) {
              final q = b[nr * 9 + nc];
              if (!screen) {
                if (q == 0) {
                  if (!capOnly) out.add(sq | ((nr * 9 + nc) << 7));
                } else {
                  screen = true;
                }
              } else if (q != 0) {
                if ((q > 0) != (s > 0)) out.add(sq | ((nr * 9 + nc) << 7));
                break;
              }
              nr += d[0];
              nc += d[1];
            }
          }
          break;
        case P:
          final fw = s > 0 ? -1 : 1;
          if (_inB(r + fw, c)) add(sq, (r + fw) * 9 + c);
          if (s > 0 ? r <= 4 : r >= 5) {
            if (c > 0) add(sq, sq - 1);
            if (c < 8) add(sq, sq + 1);
          }
          break;
      }
    }
    return out;
  }

  /// Tướng của bên [s] có đang bị chiếu không
  @override
  bool inCheck(int s) {
    final k = s > 0 ? kR : kB;
    if (k < 0) return true;
    final r = k ~/ 9, c = k - (k ~/ 9) * 9, e = -s;
    for (final d in _ORTH) {
      var nr = r + d[0], nc = c + d[1];
      var found = false;
      while (_inB(nr, nc)) {
        final q = b[nr * 9 + nc];
        if (q != 0) {
          if (!found) {
            if (q == e * R || (q == e * K && d[1] == 0)) return true;
            found = true;
          } else {
            if (q == e * C) return true;
            break;
          }
        }
        nr += d[0];
        nc += d[1];
      }
    }
    for (final l in _NLEG) {
      for (var j = 2; j < 6; j += 2) {
        final nr = r - l[j], nc = c - l[j + 1];
        if (!_inB(nr, nc) || b[nr * 9 + nc] != e * N) continue;
        if (b[(nr + l[0]) * 9 + nc + l[1]] == 0) return true;
      }
    }
    final pr = r + (s > 0 ? -1 : 1); // tốt đối phương đứng phía trước Tướng
    if (_inB(pr, c) && b[pr * 9 + c] == e * P) return true;
    if (c > 0 && b[k - 1] == e * P) return true;
    if (c < 8 && b[k + 1] == e * P) return true;
    return false;
  }

  @override
  bool hasBig(int s) {
    for (var i = 0; i < 90; i++) {
      final p = b[i] * s;
      if (p == R || p == N || p == C) return true;
    }
    return false;
  }

  @override
  int evalSide() => side * ev + 10;

  /// Ký hiệu kiểu Việt Nam: "Pháo 2 bình 5", "Mã 8 tiến 7", "Xe trước tiến 1"
  @override
  String moveName(int m) {
    final f = m & 127, t = m >> 7, p = b[f];
    if (p == 0) return '?';
    final s = p > 0 ? 1 : -1, tp = p * s;
    final fr = f ~/ 9, fc = f % 9, tr = t ~/ 9, tc = t % 9;
    int col(int c) => s > 0 ? 9 - c : c + 1;
    var id = '${col(fc)}';
    final same = <int>[];
    for (var r = 0; r < 10; r++) {
      if (b[r * 9 + fc] == p) same.add(r);
    }
    if (same.length == 2 && tp != K) {
      final front = s > 0 ? (same[0] < same[1] ? same[0] : same[1]) : (same[0] > same[1] ? same[0] : same[1]);
      id = fr == front ? 'trước' : 'sau';
    }
    String act;
    if (fr == tr) {
      act = 'bình ${col(tc)}';
    } else {
      final fwd = s > 0 ? fr - tr : tr - fr;
      final num = tp == N || tp == B || tp == A ? col(tc) : (tr - fr).abs();
      act = '${fwd > 0 ? 'tiến ' : 'thoái '}$num';
    }
    return '${PIECE_NAME[tp]} $id $act';
  }

  @override
  String moveKey(int m) => moveName(m);

  @override
  Outcome? outcome() {
    // cờ tướng: hết nước đi cũng là thua
    if (legalMoves().isEmpty) return Outcome(-side, inCheck(side) ? 'mate' : 'stalemate');
    return repCount() >= 3 ? const Outcome(0, 'repetition') : null;
  }

  @override
  int fromUci(String u) {
    if (!_uciRe.hasMatch(u)) return 0;
    int sq(int i) => (9 - (u.codeUnitAt(i + 1) - 48)) * 9 + (u.codeUnitAt(i) - 97);
    final m = sq(0) | (sq(2) << 7);
    return isLegal(m) ? m : 0;
  }
}

final _uciRe = RegExp(r'^[a-i]\d[a-i]\d$');
