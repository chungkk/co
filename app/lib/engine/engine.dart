// ignore_for_file: constant_identifier_names, non_constant_identifier_names
// Khung chung cho các môn cờ quân: thế cờ, luật và tìm kiếm alpha-beta (port từ site/js/search.js).
// Mỗi môn có một [Rules] và một lớp con của [Pos]: xiangqi.dart, chess.dart.
import 'dart:typed_data';

import 'chess.dart';
import 'xiangqi.dart';

export 'xiangqi.dart' show START_FEN;

/// K: mã Tướng/Vua ở mọi môn. RED = bên đi trước (Đỏ, Trắng), BLACK = bên đi sau.
const int K = 1, RED = 1, BLACK = -1;
const int MATE = 30000, INF = 32000, MAXPLY = 96;

// Nước đi: ô đi | ô đến << 7 | quân phong cấp << 14 (cờ vua)
int moveFrom(int m) => m & 127;
int moveTo(int m) => (m >> 7) & 127;
int makeMove(int f, int t) => f | (t << 7);

/// Luật của một môn cờ
abstract class Rules {
  const Rules();

  /// Mã môn, dùng chung với máy chủ và bản web: tuong | vua
  String get id;
  int get rows;
  int get cols;
  int get cells => rows * cols;

  /// Mã quân Tốt, giá trị và tên theo mã quân
  int get pawn;
  List<int> get val;
  List<String> get pieceName;

  /// Số bit của một nước đi (cỡ bảng lịch sử khi tìm kiếm)
  int get histBits;

  /// Hết nước mà không bị chiếu: hòa (cờ vua) hay thua (cờ tướng)
  bool get stalemateDraw;

  /// Hệ số đưa điểm của máy chủ về thang của engine trong app
  double get remoteScale;
  String get startFen;
  Pos fromFen(String fen);
}

const allRules = <Rules>[XqRules(), ChessRules()];

/// Môn đang chơi. Mỗi isolate có một bản riêng: isolate tìm nước đặt lại lúc khởi động.
Rules rules = allRules[0];

/// Ván đã kết thúc: [winner] RED, BLACK hoặc 0 (hòa)
class Outcome {
  final int winner;
  final String reason; // mate | stalemate | repetition | fifty | material
  const Outcome(this.winner, this.reason);
}

abstract class Pos {
  final Int8List b;
  int side = RED;
  int h1 = 0, h2 = 0, kR = -1, kB = -1;
  List<int> hs1 = [], hs2 = [];

  Pos.base(int cells) : b = Int8List(cells);

  /// Thế cờ của môn đang chơi ([rules])
  factory Pos.fromFen(String fen) => rules.fromFen(fen);
  factory Pos.start() => rules.fromFen(rules.startFen);

  /// Tính lại hash, điểm, vị trí Tướng sau khi sửa [b] trực tiếp
  void recompute();
  Pos clone();
  String toFen();
  void make(int m);
  void unmake();
  void makeNull();
  void unmakeNull();
  List<int> gen(bool capOnly, [int? sideArg]);
  bool inCheck(int s);
  bool hasBig(int s);
  int evalSide();

  /// Tên nước đi để hiện cho người chơi
  String moveName(int m);

  /// Ký hiệu cố định của nước đi, không theo tùy chọn hiển thị
  String moveKey(int m);
  Outcome? outcome();

  /// Nước theo ký hiệu UCI của máy chủ; 0 = không hợp lệ
  int fromUci(String u);

  /// Quân bị nước [m] ăn (0 = không ăn)
  int captured(int m) => b[(m >> 7) & 127];

  /// Hòa theo luật mà không cần xét hết nước (50 nước, thiếu quân)
  bool isDraw() => false;

  /// lịch sử các thế cờ trước (để nhận biết lặp)
  List<List<int>> historyPairs() => [
    for (var i = 0; i < hs1.length - 1; i++) [hs1[i], hs2[i]],
  ];

  void setHistory(List<List<int>> pairs) {
    hs1 = [for (final x in pairs) x[0], h1];
    hs2 = [for (final x in pairs) x[1], h2];
  }

  List<int> legalMoves() {
    final out = <int>[], me = side;
    for (final m in gen(false)) {
      make(m);
      if (!inCheck(me)) out.add(m);
      unmake();
    }
    return out;
  }

  bool isLegal(int m) {
    if (!gen(false).contains(m)) return false;
    final me = side;
    make(m);
    final ok = !inCheck(me);
    unmake();
    return ok;
  }

  bool givesCheck(int m) {
    make(m);
    final r = inCheck(side);
    unmake();
    return r;
  }

  bool isRep() {
    final n = hs1.length - 1;
    for (var i = n - 2; i >= 0; i--) {
      if (hs1[i] == h1 && hs2[i] == h2) return true;
    }
    return false;
  }

  int repCount() {
    var n = 0;
    for (var i = 0; i < hs1.length; i++) {
      if (hs1[i] == h1 && hs2[i] == h2) n++;
    }
    return n;
  }

  /// Khóa tra sách khai cuộc, giống `pkey` bên JS
  String get key => '${(h1 & _M32).toRadixString(36)}.${(h2 & _M32).toRadixString(36)}';
}

// ---- Zobrist giống JS (mulberry32, seed cố định), số nguyên 32 bit có dấu ----
const _M32 = 0xFFFFFFFF;
int _i32(int x) {
  x &= _M32;
  return x >= 0x80000000 ? x - 0x100000000 : x;
}

int _imul(int a, int b) => (a * b) & _M32; // Dart native: nhân bọc 64 bit, 32 bit thấp vẫn đúng

int Function() mulberry32(int seed) {
  var a = seed & _M32;
  return () {
    a = (a + 0x6d2b79f5) & _M32;
    var t = _imul(a ^ (a >> 15), 1 | a);
    t = ((t + _imul(t ^ (t >> 7), 61 | t)) & _M32) ^ t;
    return _i32(t ^ (t >> 14));
  };
}

// ---------------- Tìm kiếm ----------------
const _EXACT = 0, _LOWER = 1, _UPPER = 2;

class SearchOpts {
  final int? timeMs;
  final int? depth;
  final int multipv;
  const SearchOpts({this.timeMs, this.depth, this.multipv = 1});
}

class PvLine {
  final int move, score;
  final List<int> pv;
  PvLine(this.move, this.score, this.pv);
}

class RootScore {
  final int move, score;
  final bool exact;
  RootScore(this.move, this.score, this.exact);
}

class SearchResult {
  final List<PvLine> multi;
  final List<RootScore> all;
  final int depth, nodes, ms;
  final bool noMoves;
  SearchResult(this.multi, this.all, this.depth, this.nodes, this.ms, {this.noMoves = false});
}

class _RootEntry {
  int m, s;
  bool exact;
  List<int> pv;
  _RootEntry(this.m, this.s, this.exact, this.pv);
}

class Search {
  final List<int> _val = rules.val;
  final bool _stale = rules.stalemateDraw;
  static const _size = 1 << 20;
  final int _mask = _size - 1;
  final Int32List _tk = Int32List(_size), _tm = Int32List(_size), _ts = Int32List(_size);
  final Int8List _td = Int8List(_size)..fillRange(0, _size, -1), _tf = Int8List(_size);
  final Int32List _hist = Int32List(1 << rules.histBits), _killers = Int32List(MAXPLY * 2);
  final List<Int32List> _pv = List.generate(MAXPLY + 1, (_) => Int32List(MAXPLY + 1));
  final Int32List _pvLen = Int32List(MAXPLY + 1);
  late Pos _pos;
  int _nodes = 0;
  bool _stop = false;
  int _deadline = 0;
  final Stopwatch _clock = Stopwatch()..start();

  void _ttStore(Pos pos, int d, int s, int f, int m, int ply) {
    final i = pos.h1 & _mask;
    if (_tk[i] == pos.h2 && _td[i] > d && f != _EXACT) return;
    if (s > MATE - 500) {
      s += ply;
    } else if (s < -MATE + 500) {
      s -= ply;
    }
    _tk[i] = pos.h2;
    _td[i] = d;
    _ts[i] = s;
    _tf[i] = f;
    _tm[i] = m;
  }

  List<int> _order(Pos pos, List<int> moves, int ttm, int ply) {
    final b = pos.b, sc = List<int>.filled(moves.length, 0);
    final k1 = _killers[ply * 2], k2 = _killers[ply * 2 + 1];
    for (var i = 0; i < moves.length; i++) {
      final m = moves[i], q = b[(m >> 7) & 127];
      if (m == ttm) {
        sc[i] = 10000000;
      } else if (q != 0) {
        final a = b[m & 127];
        sc[i] = 1000000 + _val[q > 0 ? q : -q] * 10 - _val[a > 0 ? a : -a] ~/ 10 + ((q == K || q == -K) ? 100000 : 0);
      } else if (m >> 14 != 0) {
        sc[i] = 950000; // phong cấp
      } else if (m == k1) {
        sc[i] = 900000;
      } else if (m == k2) {
        sc[i] = 800000;
      } else {
        sc[i] = _hist[m];
      }
    }
    return sc;
  }

  bool _tick() {
    if ((++_nodes & 2047) == 0 && _clock.elapsedMilliseconds > _deadline) _stop = true;
    return _stop;
  }

  void _copyPv(int ply, int m) {
    final dst = _pv[ply], src = _pv[ply + 1];
    dst[ply] = m;
    final n = _pvLen[ply + 1];
    for (var k = ply + 1; k < n; k++) {
      dst[k] = src[k];
    }
    _pvLen[ply] = n > ply + 1 ? n : ply + 1;
  }

  static void _pick(List<int> moves, List<int> sc, int i) {
    var bi = i;
    for (var j = i + 1; j < moves.length; j++) {
      if (sc[j] > sc[bi]) bi = j;
    }
    if (bi != i) {
      var x = moves[i];
      moves[i] = moves[bi];
      moves[bi] = x;
      x = sc[i];
      sc[i] = sc[bi];
      sc[bi] = x;
    }
  }

  int _nm(int d, int a, int b, int ply, bool nullOk) {
    final pos = _pos;
    _pvLen[ply] = ply;
    if (_tick()) return 0;
    if (ply > 0 && (pos.isRep() || (_stale && pos.isDraw()))) return 0;
    if (ply >= MAXPLY - 1) return pos.evalSide();
    // cắt tỉa theo khoảng cách chiếu bí
    final ma = -MATE + ply, mb = MATE - ply - 1;
    if (a < ma) a = ma;
    if (b > mb) b = mb;
    if (a >= b) return a;
    final inC = pos.inCheck(pos.side);
    if (inC) d++;
    if (d <= 0) return _qs(a, b, ply);
    final ti = pos.h1 & _mask;
    var ttm = 0;
    if (_tk[ti] == pos.h2 && _td[ti] >= 0) {
      ttm = _tm[ti];
      if (_td[ti] >= d && ply > 0) {
        var s = _ts[ti];
        if (s > MATE - 500) {
          s -= ply;
        } else if (s < -MATE + 500) {
          s += ply;
        }
        final f = _tf[ti];
        if (f == _EXACT || (f == _LOWER && s >= b) || (f == _UPPER && s <= a)) return s;
      }
    }
    if (nullOk && !inC && d >= 3 && b < MATE - 500 && b - a == 1 && pos.hasBig(pos.side) && pos.evalSide() >= b) {
      pos.makeNull();
      final s = -_nm(d - 3, -b, -b + 1, ply + 1, false);
      pos.unmakeNull();
      if (_stop) return 0;
      if (s >= b) return b;
    }
    final moves = pos.gen(false), sc = _order(pos, moves, ttm, ply);
    final me = pos.side, a0 = a;
    var best = -INF, bestM = 0, legal = 0;
    for (var i = 0; i < moves.length; i++) {
      _pick(moves, sc, i);
      final m = moves[i], isCap = pos.b[(m >> 7) & 127] != 0 || m >> 14 != 0;
      pos.make(m);
      if (pos.inCheck(me)) {
        pos.unmake();
        continue;
      }
      legal++;
      int s;
      if (legal == 1) {
        s = -_nm(d - 1, -b, -a, ply + 1, true);
      } else {
        var red = 0;
        if (d >= 3 && legal > 4 && !isCap && !inC && sc[i] < 800000 && !pos.inCheck(pos.side)) red = legal > 12 && d >= 5 ? 2 : 1;
        s = -_nm(d - 1 - red, -a - 1, -a, ply + 1, true);
        if (s > a && red > 0) s = -_nm(d - 1, -a - 1, -a, ply + 1, true);
        if (s > a && s < b) s = -_nm(d - 1, -b, -a, ply + 1, true);
      }
      pos.unmake();
      if (_stop) return 0;
      if (s > best) {
        best = s;
        bestM = m;
        if (s > a) {
          a = s;
          _copyPv(ply, m);
          if (a >= b) {
            if (!isCap) {
              if (_killers[ply * 2] != m) {
                _killers[ply * 2 + 1] = _killers[ply * 2];
                _killers[ply * 2] = m;
              }
              _hist[m] += d * d;
            }
            break;
          }
        }
      }
    }
    if (legal == 0) return _stale && !inC ? 0 : -MATE + ply; // cờ tướng: hết nước đi cũng là thua
    _ttStore(pos, d, best, best <= a0 ? _UPPER : (best >= b ? _LOWER : _EXACT), bestM, ply);
    return best;
  }

  int _qs(int a, int b, int ply) {
    final pos = _pos;
    _pvLen[ply] = ply;
    if (_tick()) return 0;
    if (ply >= MAXPLY - 1) return pos.evalSide();
    final inC = pos.inCheck(pos.side);
    var best = -INF;
    if (!inC) {
      final st = pos.evalSide();
      if (st >= b) return st;
      if (st > a) a = st;
      best = st;
    }
    final moves = pos.gen(!inC), sc = _order(pos, moves, 0, ply), me = pos.side;
    var legal = 0;
    for (var i = 0; i < moves.length; i++) {
      _pick(moves, sc, i);
      final m = moves[i];
      pos.make(m);
      if (pos.inCheck(me)) {
        pos.unmake();
        continue;
      }
      legal++;
      final s = -_qs(-b, -a, ply + 1);
      pos.unmake();
      if (_stop) return 0;
      if (s > best) {
        best = s;
        if (s > a) {
          a = s;
          _copyPv(ply, m);
          if (a >= b) break;
        }
      }
    }
    if (inC && legal == 0) return -MATE + ply;
    return best;
  }

  SearchResult run(Pos pos, SearchOpts opts) {
    _pos = pos;
    _nodes = 0;
    _stop = false;
    final t0 = _clock.elapsedMilliseconds;
    final time = opts.timeMs ?? 1000;
    final maxD = (opts.depth ?? 60) < MAXPLY - 10 ? (opts.depth ?? 60) : MAXPLY - 10;
    final mpv = opts.multipv;
    _hist.fillRange(0, _hist.length, 0);
    _killers.fillRange(0, _killers.length, 0);
    var root = [
      for (final m in pos.legalMoves()) _RootEntry(m, -INF, false, [m]),
    ];
    if (root.isEmpty) return SearchResult([], [], 0, 0, 0, noMoves: true);
    // sắp xếp ban đầu: ăn quân giá trị cao trước (sort ổn định như JS)
    final sc0 = _order(pos, [for (final e in root) e.m], 0, 0);
    final idx = List.generate(root.length, (i) => i);
    _stableSort(idx, (x, y) => sc0[y] - sc0[x]);
    root = [for (final i in idx) root[i]];
    var depth = 0;
    for (var d = 1; d <= maxD; d++) {
      _deadline = d == 1 ? 1 << 62 : t0 + time;
      final res = <_RootEntry>[];
      final exacts = <int>[];
      for (final e in root) {
        final thr = exacts.length >= mpv ? exacts[mpv - 1] : -INF;
        pos.make(e.m);
        int s;
        if (thr == -INF) {
          s = -_nm(d - 1, -INF, INF, 1, true);
        } else {
          s = -_nm(d - 1, -thr - 1, -thr, 1, true);
          if (s > thr && !_stop) s = -_nm(d - 1, -INF, -thr, 1, true);
        }
        pos.unmake();
        if (_stop) break;
        final exact = s > thr;
        final pv = [e.m];
        for (var k = 1; k < _pvLen[1]; k++) {
          pv.add(_pv[1][k]);
        }
        res.add(_RootEntry(e.m, s, exact, exact ? pv : e.pv));
        if (exact) {
          exacts.add(s);
          exacts.sort((x, y) => y - x);
        }
      }
      if (_stop) break;
      _stableSort(res, (x, y) {
        final ex = (y.exact ? 1 : 0) - (x.exact ? 1 : 0);
        return ex != 0 ? ex : y.s - x.s;
      });
      root = res;
      depth = d;
      final bs = root[0].s;
      if (bs > MATE - 500 && MATE - bs <= d) break;
      if (root.length == 1 && d >= 4) break;
      if (_clock.elapsedMilliseconds - t0 > time * 0.5) break;
    }
    final multi = [for (final e in root.where((e) => e.exact).take(mpv)) PvLine(e.m, e.s, e.pv)];
    return SearchResult(multi, [for (final e in root) RootScore(e.m, e.s, e.exact)], depth, _nodes, _clock.elapsedMilliseconds - t0);
  }
}

/// Sắp xếp ổn định (insertion/merge) để khớp Array.prototype.sort của JS
void _stableSort<T>(List<T> a, int Function(T, T) cmp) {
  if (a.length < 2) return;
  final tmp = List<T>.of(a);
  _mergeSort(a, tmp, 0, a.length, cmp);
}

void _mergeSort<T>(List<T> a, List<T> tmp, int lo, int hi, int Function(T, T) cmp) {
  if (hi - lo < 2) return;
  final mid = (lo + hi) >> 1;
  _mergeSort(a, tmp, lo, mid, cmp);
  _mergeSort(a, tmp, mid, hi, cmp);
  var i = lo, j = mid, k = lo;
  while (i < mid && j < hi) {
    tmp[k++] = cmp(a[j], a[i]) < 0 ? a[j++] : a[i++];
  }
  while (i < mid) {
    tmp[k++] = a[i++];
  }
  while (j < hi) {
    tmp[k++] = a[j++];
  }
  for (var x = lo; x < hi; x++) {
    a[x] = tmp[x];
  }
}
