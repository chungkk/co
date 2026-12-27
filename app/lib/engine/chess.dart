// ignore_for_file: constant_identifier_names, non_constant_identifier_names
// Cờ vua: luật (nhập thành, bắt Tốt qua đường, phong cấp), sinh nước, đánh giá, ký hiệu nước đi.
// Port 1-1 từ site/js/vua-engine.js. Hash Zobrist phải khớp bản JS từng bit vì sách khai cuộc dùng hash làm khóa.
// Ô 0..63 = hàng * 8 + cột, hàng 0 là hàng 8 (phía Đen).
import 'dart:math' as math;
import 'dart:typed_data';

import 'engine.dart';

const int Q = 2, R = 3, B = 4, N = 5, P = 6;
const _VAL = [0, 0, 950, 500, 330, 320, 100];
const CHESS_START = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -';
const _NAMES = ['', 'Vua', 'Hậu', 'Xe', 'Tượng', 'Mã', 'Tốt'];
const _FEN_MAP = {'k': K, 'q': Q, 'r': R, 'b': B, 'n': N, 'p': P};
const _FEN_CH = ['', 'k', 'q', 'r', 'b', 'n', 'p'];

class ChessRules extends Rules {
  const ChessRules();
  @override
  String get id => 'vua';
  @override
  int get rows => 8;
  @override
  int get cols => 8;
  @override
  int get pawn => P;
  @override
  List<int> get val => _VAL;
  @override
  List<String> get pieceName => _NAMES;
  @override
  int get histBits => 17;
  @override
  bool get stalemateDraw => true;
  @override
  double get remoteScale => 1;
  @override
  String get startFen => CHESS_START;
  @override
  Pos fromFen(String fen) => ChessPos.fromFen(fen);
}

const _ORTH = [(-1, 0), (1, 0), (0, -1), (0, 1)];
const _DIAG = [(-1, -1), (-1, 1), (1, -1), (1, 1)];
const _ALL8 = [..._ORTH, ..._DIAG];
const _KNIGHT = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)];
bool _inB(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

// các đường đi tính sẵn cho từng ô
List<List<Uint8List>> _rays(List<(int, int)> dirs) => List.generate(
  64,
  (s) => [
    for (final (dr, dc) in dirs)
      if (_inB((s >> 3) + dr, (s & 7) + dc))
        Uint8List.fromList([
          for (var r = (s >> 3) + dr, c = (s & 7) + dc; _inB(r, c); r += dr, c += dc) r * 8 + c,
        ]),
  ],
  growable: false,
);
List<Uint8List> _steps(List<(int, int)> dirs) => List.generate(
  64,
  (s) => Uint8List.fromList([
    for (final (dr, dc) in dirs)
      if (_inB((s >> 3) + dr, (s & 7) + dc)) ((s >> 3) + dr) * 8 + (s & 7) + dc,
  ]),
  growable: false,
);
final _RO = _rays(_ORTH), _RD = _rays(_DIAG), _RA = _rays(_ALL8);
final _SN = _steps(_KNIGHT), _SK = _steps(_ALL8);
// ô bên Trắng/Đen có thể ăn bằng Tốt
final _PW = _steps(const [(-1, -1), (-1, 1)]), _PB = _steps(const [(1, -1), (1, 1)]);

// Bảng vị trí nhìn từ phía Trắng, hàng 0 là hàng 8: giữa ván và tàn cuộc
Int16List _t(String s) => Int16List.fromList([for (final x in s.trim().split(RegExp(r'\s+'))) int.parse(x)]);
final _PAWN_M = _t('''
  0 0 0 0 0 0 0 0
  50 50 50 50 50 50 50 50
  12 14 22 32 32 22 14 12
  4 6 12 28 28 10 6 4
  -2 0 6 24 24 0 0 -2
  2 0 -4 4 4 -8 0 2
  2 8 6 -18 -18 10 10 2
  0 0 0 0 0 0 0 0''');
final _PAWN_E = _t('''
  0 0 0 0 0 0 0 0
  95 92 88 84 84 88 92 95
  56 54 50 46 46 50 54 56
  30 26 22 18 18 22 26 30
  14 12 8 6 6 8 12 14
  6 6 4 6 6 4 6 6
  6 6 8 8 8 6 6 6
  0 0 0 0 0 0 0 0''');
final _KNIGHT_T = _t('''
  -50 -36 -28 -26 -26 -28 -36 -50
  -36 -16 2 4 4 2 -16 -36
  -26 6 16 20 20 16 6 -26
  -24 8 20 26 26 20 8 -24
  -26 4 16 22 22 16 4 -26
  -30 4 12 14 14 14 4 -30
  -40 -20 0 4 4 0 -20 -40
  -52 -34 -30 -26 -26 -30 -34 -52''');
final _BISHOP_T = _t('''
  -20 -10 -10 -10 -10 -10 -10 -20
  -10 2 0 0 0 0 2 -10
  -8 4 8 10 10 8 4 -8
  -6 6 8 14 14 8 6 -6
  -4 4 14 14 14 14 4 -4
  -4 12 12 12 12 12 12 -4
  -8 16 4 6 6 4 16 -8
  -20 -8 -14 -10 -10 -14 -8 -20''');
final _ROOK_T = _t('''
  6 6 8 10 10 8 6 6
  14 18 18 18 18 18 18 14
  -4 0 2 4 4 2 0 -4
  -6 0 0 2 2 0 0 -6
  -6 0 0 2 2 0 0 -6
  -6 0 0 2 2 0 0 -6
  -8 0 0 4 4 0 0 -8
  -4 -4 2 10 10 6 -6 -6''');
final _QUEEN_T = _t('''
  -16 -6 -4 0 0 -4 -6 -16
  -10 -6 2 2 2 2 0 -8
  -6 0 4 8 8 6 4 -4
  -4 0 6 8 8 6 2 -4
  -4 0 6 8 8 6 0 -4
  -8 4 4 4 4 4 2 -8
  -10 0 6 4 4 2 0 -10
  -18 -10 -8 2 -2 -10 -12 -20''');
final _KING_M = _t('''
  -60 -60 -60 -70 -70 -60 -60 -60
  -50 -50 -50 -60 -60 -50 -50 -50
  -40 -40 -50 -60 -60 -50 -40 -40
  -30 -40 -40 -50 -50 -40 -40 -30
  -20 -30 -40 -44 -44 -40 -30 -20
  -8 -16 -22 -28 -28 -22 -16 -8
  14 14 -6 -16 -16 -8 14 14
  18 30 10 -4 0 4 32 18''');
final _KING_E = _t('''
  -50 -34 -24 -18 -18 -24 -34 -50
  -28 -10 4 8 8 4 -10 -28
  -18 8 22 28 28 22 8 -18
  -14 8 26 34 34 26 8 -14
  -16 4 22 32 32 22 4 -16
  -20 0 12 20 20 12 0 -20
  -30 -14 0 6 6 0 -14 -30
  -52 -36 -26 -24 -24 -26 -36 -52''');
const _PHASE = [0, 0, 4, 2, 1, 1, 0]; // tổng 24 lúc đầu ván
const _EVAL = [0, 0, 980, 500, 335, 325, 88], _EVALE = [0, 0, 960, 530, 320, 300, 112];

// điểm có dấu (dương = Trắng) của quân p ở ô sq, xếp theo (p + 6) * 64 + sq
Int16List _scores(List<int> base, List<Int16List> tb) {
  final a = Int16List(13 * 64);
  for (var t = 1; t <= 6; t++) {
    for (var s = 0; s < 64; s++) {
      a[(6 + t) * 64 + s] = base[t] + tb[t - 1][s];
      a[(6 - t) * 64 + s] = -(base[t] + tb[t - 1][s ^ 56]);
    }
  }
  return a;
}

final _SM = _scores(_EVAL, [_KING_M, _QUEEN_T, _ROOK_T, _BISHOP_T, _KNIGHT_T, _PAWN_M]);
final _SE = _scores(_EVALE, [_KING_E, _QUEEN_T, _ROOK_T, _BISHOP_T, _KNIGHT_T, _PAWN_E]);

class _Zob {
  final z1 = Int32List(13 * 64), z2 = Int32List(13 * 64);
  final c1 = Int32List(16), c2 = Int32List(16), e1 = Int32List(8), e2 = Int32List(8);
  late final int s1, s2;
  _Zob() {
    final rnd = mulberry32(20261227);
    for (final (x, y) in [(z1, z2), (c1, c2), (e1, e2)]) {
      for (var i = 0; i < x.length; i++) {
        x[i] = rnd();
        y[i] = rnd();
      }
    }
    s1 = rnd();
    s2 = rnd();
  }
}

final _Z = _Zob();
final _Z1 = _Z.z1, _Z2 = _Z.z2, _C1 = _Z.c1, _C2 = _Z.c2, _E1 = _Z.e1, _E2 = _Z.e2;
final int _ZS1 = _Z.s1, _ZS2 = _Z.s2;

// quyền nhập thành còn lại khi có quân rời khỏi / bị ăn ở ô này
final _CMASK = Uint8List(64)
  ..fillRange(0, 64, 15)
  ..[60] = 12
  ..[63] = 14
  ..[56] = 13
  ..[4] = 3
  ..[7] = 11
  ..[0] = 7;

const _PASS = [0, 6, 12, 24, 46, 80, 130, 0]; // theo số hàng đã tiến

/// Che chắn trước Vua: thiếu Tốt ở cột của Vua và hai cột bên thì trừ điểm
int _shield(Int8List far, int c, int home) {
  var d = 0;
  for (var x = c - 1; x <= c + 1; x++) {
    if (x < 1 || x > 8) continue;
    final r = far[x];
    if (r < 0 || r > 8) {
      d += 16;
    } else if (r != home) {
      d += (r - home).abs() == 1 ? 5 : 11;
    }
  }
  return d;
}

String sqName(int s) => '${'abcdefgh'[s & 7]}${8 - (s >> 3)}';

/// Hiện nước đi theo ký hiệu quốc tế (K Q R B N) thay cho chữ Việt (V H X T M)
bool chessIntl = false;

final _epRe = RegExp(r'^[a-h][36]$');
final _uciRe = RegExp(r'^[a-h][1-8][a-h][1-8][nbrq]?$');

class ChessPos extends Pos {
  /// Quyền nhập thành (bit 1 K, 2 Q, 4 k, 8 q), ô bắt Tốt qua đường (-1: không có), số nửa nước không ăn quân/đi Tốt
  int cr = 0, ep = -1, hm = 0;
  int em = 0, ee = 0, ph = 0, np = 0;
  final List<int> _und = [];

  ChessPos() : super.base(64);

  factory ChessPos.fromFen(String fen) {
    final p = ChessPos(), b = p.b;
    final f = fen.trim().split(RegExp(r'\s+'));
    String at(int i, String d) => f.length > i ? f[i] : d;
    var r = 0, c = 0;
    for (final ch in f[0].split('')) {
      final d = int.tryParse(ch);
      if (ch == '/') {
        r++;
        c = 0;
      } else if (d != null) {
        c += d;
      } else {
        final t = _FEN_MAP[ch.toLowerCase()];
        if (t != null && r < 8 && c < 8) b[r * 8 + c] = ch == ch.toLowerCase() ? -t : t;
        c++;
      }
    }
    p.side = at(1, 'w') == 'b' ? BLACK : RED;
    // chỉ nhận quyền nhập thành khi Vua và Xe còn ở chỗ cũ
    final cr = at(2, '-'), ep = at(3, '-');
    if (cr.contains('K') && b[60] == K && b[63] == R) p.cr |= 1;
    if (cr.contains('Q') && b[60] == K && b[56] == R) p.cr |= 2;
    if (cr.contains('k') && b[4] == -K && b[7] == -R) p.cr |= 4;
    if (cr.contains('q') && b[4] == -K && b[0] == -R) p.cr |= 8;
    if (_epRe.hasMatch(ep)) {
      final e = (8 - int.parse(ep[1])) * 8 + ep.codeUnitAt(0) - 97, pawn = e + (p.side > 0 ? 8 : -8);
      if ((e >> 3) == (p.side > 0 ? 2 : 5) && b[e] == 0 && b[pawn] == -p.side * P) p.ep = e;
    }
    p.hm = math.max(0, int.tryParse(at(4, '0')) ?? 0);
    p.recompute();
    return p;
  }

  /// Có Tốt nào của bên [s] ăn qua đường được ở ô [e] không (không có thì coi như không có quyền, để nhận đúng thế lặp lại)
  bool _epUsable(int e, int s) {
    for (final f in s > 0 ? _PB[e] : _PW[e]) {
      if (b[f] == s * P) return true;
    }
    return false;
  }

  @override
  void recompute() {
    h1 = h2 = em = ee = ph = np = 0;
    kR = kB = -1;
    for (var sq = 0; sq < 64; sq++) {
      final p = b[sq];
      if (p == 0) continue;
      final i = (p + 6) * 64 + sq;
      h1 ^= _Z1[i];
      h2 ^= _Z2[i];
      em += _SM[i];
      ee += _SE[i];
      ph += _PHASE[p > 0 ? p : -p];
      np++;
      if (p == K) {
        kR = sq;
      } else if (p == -K) {
        kB = sq;
      }
    }
    if (ep >= 0 && !_epUsable(ep, side)) ep = -1;
    h1 ^= _C1[cr];
    h2 ^= _C2[cr];
    if (ep >= 0) {
      h1 ^= _E1[ep & 7];
      h2 ^= _E2[ep & 7];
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
  ChessPos clone() {
    final p = ChessPos();
    p.b.setAll(0, b);
    p
      ..side = side
      ..cr = cr
      ..ep = ep
      ..hm = hm
      ..h1 = h1
      ..h2 = h2
      ..em = em
      ..ee = ee
      ..ph = ph
      ..np = np
      ..kR = kR
      ..kB = kB
      ..hs1 = List.of(hs1)
      ..hs2 = List.of(hs2);
    return p;
  }

  /// 4 trường đầu của FEN: đủ xác định thế cờ, không đổi theo số nước đã đi
  @override
  String toFen() {
    final s = StringBuffer();
    for (var r = 0; r < 8; r++) {
      var e = 0;
      for (var c = 0; c < 8; c++) {
        final p = b[r * 8 + c];
        if (p == 0) {
          e++;
          continue;
        }
        if (e > 0) s.write(e);
        e = 0;
        s.write(p > 0 ? _FEN_CH[p].toUpperCase() : _FEN_CH[-p]);
      }
      if (e > 0) s.write(e);
      if (r < 7) s.write('/');
    }
    s.write(side > 0 ? ' w ' : ' b ');
    if (cr == 0) s.write('-');
    if (cr & 1 != 0) s.write('K');
    if (cr & 2 != 0) s.write('Q');
    if (cr & 4 != 0) s.write('k');
    if (cr & 8 != 0) s.write('q');
    s.write(ep >= 0 ? ' ${sqName(ep)}' : ' -');
    return s.toString();
  }

  void _put(int sq, int p) {
    final i = (p + 6) * 64 + sq;
    b[sq] = p;
    h1 ^= _Z1[i];
    h2 ^= _Z2[i];
    em += _SM[i];
    ee += _SE[i];
  }

  void _take(int sq, int p) {
    final i = (p + 6) * 64 + sq;
    b[sq] = 0;
    h1 ^= _Z1[i];
    h2 ^= _Z2[i];
    em -= _SM[i];
    ee -= _SE[i];
  }

  @override
  void make(int m) {
    final f = m & 127, t = (m >> 7) & 127, pr = m >> 14, p = b[f], s = side, tp = p * s;
    var q = b[t], cs = t; // quân bị ăn và ô của nó
    if (tp == P && q == 0 && (f & 7) != (t & 7)) {
      cs = t + (s > 0 ? 8 : -8);
      q = b[cs];
    }
    _und
      ..add(m)
      ..add(q)
      ..add(cs)
      ..add(h1)
      ..add(h2)
      ..add(em)
      ..add(ee)
      ..add(ph)
      ..add(cr)
      ..add(ep)
      ..add(hm);
    h1 ^= _C1[cr];
    h2 ^= _C2[cr];
    if (ep >= 0) {
      h1 ^= _E1[ep & 7];
      h2 ^= _E2[ep & 7];
    }
    if (q != 0) {
      _take(cs, q);
      np--;
      ph -= _PHASE[q > 0 ? q : -q];
    }
    _take(f, p);
    if (pr != 0) {
      _put(t, pr * s);
      ph += _PHASE[pr];
    } else {
      _put(t, p);
    }
    if (tp == K) {
      if (s > 0) {
        kR = t;
      } else {
        kB = t;
      }
      if (t - f == 2) {
        _take(t + 1, s * R);
        _put(t - 1, s * R);
      } else if (f - t == 2) {
        _take(t - 2, s * R);
        _put(t + 1, s * R);
      }
    }
    cr &= _CMASK[f] & _CMASK[t];
    hm = q != 0 || tp == P ? 0 : hm + 1;
    side = -s;
    ep = -1;
    if (tp == P && (t - f == 16 || f - t == 16) && _epUsable((f + t) >> 1, -s)) {
      ep = (f + t) >> 1;
      h1 ^= _E1[ep & 7];
      h2 ^= _E2[ep & 7];
    }
    h1 ^= _C1[cr] ^ _ZS1;
    h2 ^= _C2[cr] ^ _ZS2;
    hs1.add(h1);
    hs2.add(h2);
  }

  @override
  void unmake() {
    final u = _und;
    hm = u.removeLast();
    ep = u.removeLast();
    cr = u.removeLast();
    ph = u.removeLast();
    ee = u.removeLast();
    em = u.removeLast();
    h2 = u.removeLast();
    h1 = u.removeLast();
    final cs = u.removeLast(), q = u.removeLast(), m = u.removeLast(), f = m & 127, t = (m >> 7) & 127;
    final s = side = -side, p = m >> 14 != 0 ? s * P : b[t];
    b[t] = 0;
    b[f] = p;
    if (q != 0) {
      b[cs] = q;
      np++;
    }
    if (p == s * K) {
      if (s > 0) {
        kR = f;
      } else {
        kB = f;
      }
      if (t - f == 2) {
        b[t - 1] = 0;
        b[t + 1] = s * R;
      } else if (f - t == 2) {
        b[t + 1] = 0;
        b[t - 2] = s * R;
      }
    }
    hs1.removeLast();
    hs2.removeLast();
  }

  @override
  void makeNull() {
    _und
      ..add(h1)
      ..add(h2)
      ..add(ep)
      ..add(hm);
    if (ep >= 0) {
      h1 ^= _E1[ep & 7];
      h2 ^= _E2[ep & 7];
      ep = -1;
    }
    side = -side;
    h1 ^= _ZS1;
    h2 ^= _ZS2;
    hm++;
    hs1.add(h1);
    hs2.add(h2);
  }

  @override
  void unmakeNull() {
    final u = _und;
    hm = u.removeLast();
    ep = u.removeLast();
    h2 = u.removeLast();
    h1 = u.removeLast();
    side = -side;
    hs1.removeLast();
    hs2.removeLast();
  }

  void _slide(List<int> out, int sq, List<Uint8List> lines, int s, bool capOnly) {
    for (final line in lines) {
      for (final t in line) {
        final q = b[t];
        if (q == 0) {
          if (!capOnly) out.add(sq | (t << 7));
        } else {
          if (q * s < 0) out.add(sq | (t << 7));
          break;
        }
      }
    }
  }

  void _step(List<int> out, int sq, Uint8List list, int s, bool capOnly) {
    for (final t in list) {
      final q = b[t];
      if (q == 0 ? !capOnly : q * s < 0) out.add(sq | (t << 7));
    }
  }

  void _pawn(List<int> out, int f, int t, bool cap, bool capOnly) {
    final r = t >> 3, m = f | (t << 7);
    if (r == 0 || r == 7) {
      out.add(m | (Q << 14));
      if (!capOnly || cap) {
        out
          ..add(m | (N << 14))
          ..add(m | (R << 14))
          ..add(m | (B << 14));
      }
    } else if (cap || !capOnly) {
      out.add(m);
    }
  }

  /// Sinh nước giả hợp lệ (chưa kiểm tra tự để Vua bị chiếu). capOnly: nước ăn quân và phong Hậu
  @override
  List<int> gen(bool capOnly, [int? sideArg]) {
    final s = sideArg ?? side, out = <int>[];
    for (var sq = 0; sq < 64; sq++) {
      final p = b[sq] * s;
      if (p <= 0) continue;
      switch (p) {
        case N:
          _step(out, sq, _SN[sq], s, capOnly);
        case B:
          _slide(out, sq, _RD[sq], s, capOnly);
        case R:
          _slide(out, sq, _RO[sq], s, capOnly);
        case Q:
          _slide(out, sq, _RA[sq], s, capOnly);
        case K:
          _step(out, sq, _SK[sq], s, capOnly);
          if (!capOnly && s == side && cr & (s > 0 ? 3 : 12) != 0 && !attacked(sq, -s)) {
            if (cr & (s > 0 ? 1 : 4) != 0 && b[sq + 1] == 0 && b[sq + 2] == 0 && !attacked(sq + 1, -s)) out.add(sq | ((sq + 2) << 7));
            if (cr & (s > 0 ? 2 : 8) != 0 && b[sq - 1] == 0 && b[sq - 2] == 0 && b[sq - 3] == 0 && !attacked(sq - 1, -s)) {
              out.add(sq | ((sq - 2) << 7));
            }
          }
        case P:
          final d = s > 0 ? -8 : 8, t = sq + d;
          if (t < 0 || t > 63) break; // Tốt ở hàng cuối: chỉ có khi đang xếp thế cờ
          if (b[t] == 0) {
            _pawn(out, sq, t, false, capOnly);
            if (!capOnly && (sq >> 3) == (s > 0 ? 6 : 1) && b[t + d] == 0) out.add(sq | ((t + d) << 7));
          }
          for (final x in s > 0 ? _PW[sq] : _PB[sq]) {
            if (b[x] * s < 0) {
              _pawn(out, sq, x, true, capOnly);
            } else if (x == ep && s == side) {
              out.add(sq | (x << 7));
            }
          }
      }
    }
    return out;
  }

  /// Ô [sq] có bị bên [by] tấn công không
  bool attacked(int sq, int by) {
    for (final f in by > 0 ? _PB[sq] : _PW[sq]) {
      if (b[f] == by * P) return true;
    }
    for (final f in _SN[sq]) {
      if (b[f] == by * N) return true;
    }
    for (final f in _SK[sq]) {
      if (b[f] == by * K) return true;
    }
    final q = by * Q;
    for (final line in _RO[sq]) {
      for (final f in line) {
        final p = b[f];
        if (p == 0) continue;
        if (p == by * R || p == q) return true;
        break;
      }
    }
    for (final line in _RD[sq]) {
      for (final f in line) {
        final p = b[f];
        if (p == 0) continue;
        if (p == by * B || p == q) return true;
        break;
      }
    }
    return false;
  }

  @override
  bool inCheck(int s) {
    final k = s > 0 ? kR : kB;
    return k < 0 || attacked(k, -s);
  }

  @override
  bool isRep() {
    final n = hs1.length - 1;
    for (var i = n - 2, k = hm; i >= 0 && k > 0; i--, k--) {
      if (hs1[i] == h1 && hs2[i] == h2) return true;
    }
    return false;
  }

  /// Không bên nào còn đủ quân chiếu hết
  bool noMaterial() {
    if (np > 4) return false;
    final minor = <(int, int)>[];
    for (var i = 0; i < 64; i++) {
      final p = b[i], t = p < 0 ? -p : p;
      if (p == 0 || t == K) continue;
      if (t != B && t != N) return false;
      minor.add((p, i));
    }
    if (minor.length < 2) return true;
    int col(int i) => ((i >> 3) + i) & 1;
    return minor.length == 2 && minor[0].$1 == -minor[1].$1 && minor[0].$1.abs() == B && col(minor[0].$2) == col(minor[1].$2);
  }

  @override
  bool isDraw() => hm >= 100 || noMaterial();

  @override
  Outcome? outcome() {
    if (legalMoves().isEmpty) return inCheck(side) ? Outcome(-side, 'mate') : const Outcome(0, 'stalemate');
    if (noMaterial()) return const Outcome(0, 'material');
    if (repCount() >= 3) return const Outcome(0, 'repetition');
    return hm >= 100 ? const Outcome(0, 'fifty') : null;
  }

  @override
  bool hasBig(int s) {
    for (var i = 0; i < 64; i++) {
      final p = b[i] * s;
      if (p > K && p < P) return true;
    }
    return false;
  }

  static final _wMin = Int8List(10), _wMax = Int8List(10), _bMin = Int8List(10), _bMax = Int8List(10);

  @override
  int evalSide() {
    final ph = this.ph > 24 ? 24 : this.ph, eg = 24 - ph;
    var v = 0, bw = 0, bb = 0;
    // cấu trúc Tốt: hàng xa nhất / gần nhất của Tốt mỗi bên trên từng cột
    final wMin = _wMin..fillRange(0, 10, 9), wMax = _wMax..fillRange(0, 10, -1);
    final bMin = _bMin..fillRange(0, 10, 9), bMax = _bMax..fillRange(0, 10, -1);
    for (var i = 8; i < 56; i++) {
      final p = b[i];
      if (p == P) {
        final c = (i & 7) + 1, r = i >> 3;
        if (wMax[c] >= 0) v -= 12;
        if (r < wMin[c]) wMin[c] = r;
        if (r > wMax[c]) wMax[c] = r;
      } else if (p == -P) {
        final c = (i & 7) + 1, r = i >> 3;
        if (bMax[c] >= 0) v += 12;
        if (r < bMin[c]) bMin[c] = r;
        if (r > bMax[c]) bMax[c] = r;
      }
    }
    for (var i = 0; i < 64; i++) {
      final p = b[i];
      if (p == 0) continue;
      final c = (i & 7) + 1, r = i >> 3;
      if (p == P) {
        if (wMax[c - 1] < 0 && wMax[c + 1] < 0) v -= 12;
        if (bMin[c] > r && bMin[c - 1] >= r && bMin[c + 1] >= r) v += _PASS[7 - r] * (12 + eg) ~/ 24;
      } else if (p == -P) {
        if (bMax[c - 1] < 0 && bMax[c + 1] < 0) v += 12;
        if (wMax[c] < r && wMax[c - 1] <= r && wMax[c + 1] <= r) v -= _PASS[r] * (12 + eg) ~/ 24;
      } else if (p == B) {
        bw++;
      } else if (p == -B) {
        bb++;
      } else if (p == R) {
        if (wMax[c] < 0) v += bMax[c] < 0 ? 22 : 11;
      } else if (p == -R) {
        if (bMax[c] < 0) v -= wMax[c] < 0 ? 22 : 11;
      } else if (p == K && ph > 8) {
        v -= _shield(wMax, c, 6) * ph ~/ 24;
      } else if (p == -K && ph > 8) {
        v += _shield(bMin, c, 1) * ph ~/ 24;
      }
    }
    if (bw > 1) v += 32;
    if (bb > 1) v -= 32;
    v += (em * ph + ee * eg) ~/ 24;
    // đối phương gần như chỉ còn Vua: dồn Vua ra góc và áp sát
    if (ph <= 10 && (v > 350 || v < -350)) {
      final lose = v > 0 ? kB : kR, win = v > 0 ? kR : kB, lr = lose >> 3, lc = lose & 7;
      final d = (lr - (win >> 3)).abs() + (lc - (win & 7)).abs();
      final int edge = math.max(3 - lr, lr - 4) + math.max(3 - lc, lc - 4);
      v += (v > 0 ? 1 : -1) * (edge * 10 + (14 - d) * 4);
    }
    return side * v + 10;
  }

  /// Ký hiệu đại số ngắn. [vn]: V H X T M (Mf3, 0-0); mặc định quốc tế: K Q R B N (Nf3, O-O)
  String san(int m, {bool vn = false}) {
    final f = m & 127, t = (m >> 7) & 127, pr = m >> 14, p = b[f];
    if (p == 0) return '?';
    final tp = p > 0 ? p : -p, letters = vn ? 'ĐVHXTM' : ' KQRBN';
    String s;
    if (tp == K && (t - f).abs() == 2 && (t >> 3) == (f >> 3)) {
      s = vn ? '0-0' : 'O-O';
      if (t < f) s += vn ? '-0' : '-O';
    } else {
      final cap = b[t] != 0 || (tp == P && (f & 7) != (t & 7));
      if (tp == P) {
        s = '${cap ? '${sqName(f)[0]}x' : ''}${sqName(t)}${pr != 0 ? '=${letters[pr]}' : ''}';
      } else {
        final same = [
          for (final x in legalMoves())
            if ((x & 127) != f && ((x >> 7) & 127) == t && b[x & 127] == p) x & 127,
        ];
        var d = '';
        if (same.isNotEmpty) {
          d = same.every((x) => (x & 7) != (f & 7))
              ? sqName(f)[0]
              : same.every((x) => x >> 3 != f >> 3)
              ? sqName(f)[1]
              : sqName(f);
        }
        s = '${letters[tp]}$d${cap ? 'x' : ''}${sqName(t)}';
      }
    }
    make(m);
    if (inCheck(side)) s += legalMoves().isEmpty ? '#' : '+';
    unmake();
    return s;
  }

  @override
  String moveName(int m) => san(m, vn: !chessIntl);
  @override
  String moveKey(int m) => san(m);

  /// kể cả bắt Tốt qua đường
  @override
  int captured(int m) {
    final t = (m >> 7) & 127;
    return b[t] != 0 ? b[t] : (t == ep && b[m & 127] == side * P ? -side * P : 0);
  }

  @override
  int fromUci(String u) {
    if (!_uciRe.hasMatch(u)) return 0;
    int sq(int i) => (8 - (u.codeUnitAt(i + 1) - 48)) * 8 + (u.codeUnitAt(i) - 97);
    final m = sq(0) | (sq(2) << 7) | ((u.length > 4 ? _FEN_MAP[u[4]]! : 0) << 14);
    return isLegal(m) ? m : 0;
  }
}
