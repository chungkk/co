// Cờ úp: 15 quân mỗi bên (trừ Tướng) xáo úp vào chỗ của cờ tướng. Quân úp đi theo chỗ nó đang đứng, đi xong thì lật ra quân thật.
// Quân đã lật: Sĩ và Tượng được đi khắp bàn, các quân khác như cờ tướng.
import 'dart:math' as math;
import 'dart:typed_data';

import '../../engine/engine.dart' show K;
import '../../engine/xiangqi.dart' show A, B, C, N, P, R;

const int upCells = 90;
int mvFrom(int m) => m & 127;
int mvTo(int m) => m >> 7;
int _mv(int f, int t) => f | t << 7;

const int H = N, E = B;

const upStart = [
  -R, -H, -E, -A, -K, -A, -E, -H, -R, //
  0, 0, 0, 0, 0, 0, 0, 0, 0,
  0, -C, 0, 0, 0, 0, 0, -C, 0,
  -P, 0, -P, 0, -P, 0, -P, 0, -P,
  0, 0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0, 0,
  P, 0, P, 0, P, 0, P, 0, P,
  0, C, 0, 0, 0, 0, 0, C, 0,
  0, 0, 0, 0, 0, 0, 0, 0, 0,
  R, H, E, A, K, A, E, H, R,
];

/// 15 quân của một bên, không kể Tướng
const upSet = [R, R, H, H, E, E, A, A, C, C, P, P, P, P, P];

final Uint8List _row = Uint8List.fromList([for (var s = 0; s < 90; s++) s ~/ 9]);
final Uint8List _col = Uint8List.fromList([for (var s = 0; s < 90; s++) s % 9]);
int _abs(int x) => x < 0 ? -x : x;

final List<int> _worth = () {
  final v = List.filled(8, 0);
  v[K] = 20000;
  v[R] = 950;
  v[C] = 470;
  v[H] = 440;
  v[E] = 230;
  v[A] = 210;
  v[P] = 110;
  return v;
}();

/// Phần luật công khai của thế cờ: quân lật mang loại thật, quân úp mang loại theo chỗ đứng
class UpBoard {
  final Int8List b;
  final Uint8List hid;
  int side;
  UpBoard(this.b, this.hid, this.side);
  factory UpBoard.start() => UpBoard(
    Int8List.fromList(upStart),
    Uint8List.fromList([for (final x in upStart) x != 0 && _abs(x) != K ? 1 : 0]),
    1,
  );
  UpBoard clone() => UpBoard(Int8List.fromList(b), Uint8List.fromList(hid), side);

  static const _hs = [(-2, -1, -1, 0), (-2, 1, -1, 0), (2, -1, 1, 0), (2, 1, 1, 0), (-1, -2, 0, -1), (1, -2, 0, -1), (-1, 2, 0, 1), (1, 2, 0, 1)];

  /// Mọi nước theo cách đi của quân, kể cả nước để hở Tướng và nước ăn Tướng. [capsOnly] chỉ lấy nước ăn.
  void gen(List<int> out, [bool capsOnly = false]) {
    for (var s = 0; s < 90; s++) {
      final p = b[s];
      if (p * side <= 0) continue;
      _genFrom(s, _abs(p), out, capsOnly);
    }
  }

  void _add(int s, int r, int c, List<int> out, bool caps) {
    if (r < 0 || r > 9 || c < 0 || c > 8) return;
    final t = r * 9 + c, q = b[t];
    if (q * side > 0 || caps && q == 0) return;
    out.add(_mv(s, t));
  }

  void _genFrom(int s, int t, List<int> out, bool caps) {
    final r = _row[s], c = _col[s];
    switch (t) {
      case K:
        for (final (dr, dc) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final nr = r + dr, nc = c + dc;
          if (nc < 3 || nc > 5 || (side > 0 ? nr < 7 : nr > 2)) continue;
          _add(s, nr, nc, out, caps);
        }
        // hai Tướng đối mặt: coi như ăn được Tướng
        for (var x = s - side * 9; x >= 0 && x < 90; x -= side * 9) {
          final q = b[x];
          if (q == 0) continue;
          if (q == -side * K) out.add(_mv(s, x));
          break;
        }
      case A:
        for (final (dr, dc) in const [(1, 1), (1, -1), (-1, 1), (-1, -1)]) {
          final nr = r + dr, nc = c + dc;
          if (hid[s] == 1 && (nc < 3 || nc > 5 || (side > 0 ? nr < 7 : nr > 2))) continue;
          _add(s, nr, nc, out, caps);
        }
      case E:
        for (final (dr, dc) in const [(1, 1), (1, -1), (-1, 1), (-1, -1)]) {
          final nr = r + 2 * dr, nc = c + 2 * dc;
          if (nr < 0 || nr > 9 || nc < 0 || nc > 8 || b[(r + dr) * 9 + c + dc] != 0) continue;
          _add(s, nr, nc, out, caps);
        }
      case H:
        for (final (dr, dc, lr, lc) in _hs) {
          final nr = r + dr, nc = c + dc;
          if (nr < 0 || nr > 9 || nc < 0 || nc > 8 || b[(r + lr) * 9 + c + lc] != 0) continue;
          _add(s, nr, nc, out, caps);
        }
      case R:
      case C:
        for (var d = 0; d < 4; d++) {
          final step = const [1, -1, 9, -9][d], n = d == 0 ? 8 - c : d == 1 ? c : d == 2 ? 9 - r : r;
          var x = s, screen = false;
          for (var i = 0; i < n; i++) {
            x += step;
            final q = b[x];
            if (!screen) {
              if (q == 0) {
                if (!caps) out.add(_mv(s, x));
              } else if (t == R) {
                if (q * side < 0) out.add(_mv(s, x));
                break;
              } else {
                screen = true;
              }
            } else if (q != 0) {
              if (q * side < 0) out.add(_mv(s, x));
              break;
            }
          }
        }
      case P:
        _add(s, r - side, c, out, caps);
        if (side > 0 ? r <= 4 : r >= 5) {
          _add(s, r, c - 1, out, caps);
          _add(s, r, c + 1, out, caps);
        }
    }
  }

  int king(int sd) {
    for (var s = 0; s < 90; s++) {
      if (b[s] == sd * K) return s;
    }
    return -1;
  }

  /// Bên [sd] có đang bị chiếu
  bool inCheck(int sd) {
    final k = king(sd), keep = side, out = <int>[];
    side = -sd;
    gen(out, true);
    side = keep;
    return out.any((m) => mvTo(m) == k);
  }

  List<int> legal() {
    final ms = <int>[], out = <int>[];
    gen(ms);
    for (final m in ms) {
      final f = mvFrom(m), t = mvTo(m), p = b[f], q = b[t], h = hid[f], hq = hid[t];
      if (_abs(q) == K) continue;
      b[t] = p;
      b[f] = 0;
      hid[f] = 0;
      hid[t] = 0;
      if (!inCheck(side)) out.add(m);
      b[f] = p;
      b[t] = q;
      hid[f] = h;
      hid[t] = hq;
    }
    return out;
  }

  /// Đi nước [m]; [reveal] là loại quân lật ra (chỉ dùng khi quân đi đang úp)
  void make(int m, int reveal) {
    final f = mvFrom(m), t = mvTo(m);
    b[t] = hid[f] == 1 ? side * reveal : b[f];
    b[f] = 0;
    hid[f] = 0;
    hid[t] = 0;
    side = -side;
  }

  String get key {
    final sb = StringBuffer(side > 0 ? 'w' : 'b');
    for (var s = 0; s < 90; s++) {
      sb.writeCharCode(75 + b[s] + (hid[s] == 1 ? 20 : 0));
    }
    return sb.toString();
  }
}

class UpReq {
  final Int8List b;
  final Uint8List hid;
  final int side;

  /// Các loại quân còn có thể nằm dưới quân úp, theo hiểu biết của bên đang nghĩ: [của Đỏ, của Đen]
  final List<int> poolR, poolB;

  /// Các thế đã xuất hiện và số lần, để không lặp vô ích
  final Map<String, int> seen;
  final int level, seed;
  const UpReq(this.b, this.hid, this.side, this.poolR, this.poolB, this.seen, this.level, this.seed);
}

class UpRes {
  final int move, score, depth;
  const UpRes(this.move, this.score, this.depth);
}

class _Late implements Exception {
  const _Late();
}

const int _mate = 100000;

/// Một lần giả định: mỗi quân úp được gán một loại rút ngẫu nhiên từ [pool]
class _World {
  final UpBoard p;
  final Int8List role = Int8List(90); // loại sẽ lật ra
  final Int32List val = Int32List(90); // giá trị quân ở ô, luôn dương
  final int avgR, avgB;
  int mat = 0; // nhìn từ Đỏ
  final Int32List hist;
  final List<List<int>> kill = List.generate(64, (_) => [0, 0]);
  final List<List<int>> buf = List.generate(64, (_) => <int>[]);

  _World(this.p, List<int> poolR, List<int> poolB, this.avgR, this.avgB, math.Random rnd, this.hist) {
    final a = [...poolR]..shuffle(rnd), c = [...poolB]..shuffle(rnd);
    for (var s = 0; s < 90; s++) {
      final x = p.b[s];
      if (x == 0) continue;
      if (p.hid[s] == 1) {
        final l = x > 0 ? a : c;
        role[s] = l.isEmpty ? P : l.removeLast();
        val[s] = x > 0 ? avgR : avgB;
      } else {
        val[s] = _worth[_abs(x)];
      }
      mat += x > 0 ? val[s] : -val[s];
    }
  }
}

class UpAi {
  final Stopwatch _sw = Stopwatch()..start();
  final int limitMs;
  int nodes = 0;
  late _World w; // ignore: library_private_types_in_public_api
  UpAi(this.limitMs);

  static int _pst(int p, bool hid, int s) {
    if (hid) return 0;
    final r = p > 0 ? 9 - _row[s] : _row[s], c = _col[s], mid = 4 - _abs(c - 4);
    return switch (_abs(p)) {
      P => r >= 5 ? (r == 9 ? 10 : 35 + 6 * mid) : 0,
      H => 4 * mid + 4 * math.min(r, 7),
      R => 12 + 2 * mid + 2 * math.min(r, 8),
      C => 5 * mid,
      A || E => r >= 4 ? 18 + 3 * mid : 4 * mid,
      K => -14 * r - (c == 4 ? 0 : 6),
      _ => 0,
    };
  }

  int _eval() {
    var v = w.mat;
    final b = w.p.b, h = w.p.hid;
    for (var s = 0; s < 90; s++) {
      final x = b[s];
      if (x == 0) continue;
      final q = _pst(x, h[s] == 1, s);
      v += x > 0 ? q : -q;
    }
    return w.p.side * v + 12;
  }

  void _tick() {
    if ((++nodes & 511) == 0 && _sw.elapsedMilliseconds > limitMs) throw const _Late();
  }

  void _order(List<int> ms, int ply, int first) {
    final b = w.p.b, k = w.kill[ply & 63], val = w.val, hist = w.hist;
    int sc(int m) {
      if (m == first) return 1 << 30;
      final t = mvTo(m);
      if (b[t] != 0) return (1 << 24) + val[t] * 8 - val[mvFrom(m)];
      if (m == k[0] || m == k[1]) return 1 << 23;
      return hist[m];
    }

    // sắp chèn: danh sách ngắn, không cấp phát thêm
    final ss = Int32List(ms.length);
    for (var i = 0; i < ms.length; i++) {
      final m = ms[i], x = sc(m);
      var j = i;
      while (j > 0 && ss[j - 1] < x) {
        ss[j] = ss[j - 1];
        ms[j] = ms[j - 1];
        j--;
      }
      ss[j] = x;
      ms[j] = m;
    }
  }

  int _with(int m, int Function() f) {
    final p = w.p, from = mvFrom(m), to = mvTo(m);
    final a = p.b[from], q = p.b[to], ha = p.hid[from], hq = p.hid[to], va = w.val[from], vq = w.val[to], ra = w.role[from], rq = w.role[to];
    w.mat += q > 0 ? -vq : vq;
    p.make(m, ra);
    w.val[to] = va; // quân lật trong lúc tính vẫn tính giá trung bình: máy không được "biết trước" lật ra gì
    w.val[from] = 0;
    w.role[from] = 0;
    w.role[to] = 0;
    try {
      return f();
    } finally {
      p.side = -p.side;
      p.b[from] = a;
      p.b[to] = q;
      p.hid[from] = ha;
      p.hid[to] = hq;
      w.val[from] = va;
      w.val[to] = vq;
      w.role[from] = ra;
      w.role[to] = rq;
      w.mat += q > 0 ? vq : -vq;
    }
  }

  int _quiet(int alpha, int beta, int ply) {
    _tick();
    final e = _eval();
    if (e >= beta || ply > 40) return e;
    if (e > alpha) alpha = e;
    final ms = w.buf[ply]..clear();
    w.p.gen(ms, true);
    _order(ms, ply, 0);
    var best = e;
    for (var i = 0; i < ms.length; i++) {
      final m = ms[i], q = w.p.b[mvTo(m)];
      if (_abs(q) == K) return _mate - ply;
      if (e + w.val[mvTo(m)] + 120 < alpha) continue;
      final v = _with(m, () => -_quiet(-beta, -alpha, ply + 1));
      if (v > best) best = v;
      if (v > alpha) alpha = v;
      if (alpha >= beta) break;
    }
    return best;
  }

  int search(int depth, int alpha, int beta, int ply) {
    if (depth <= 0) return _quiet(alpha, beta, ply);
    _tick();
    final ms = w.buf[ply]..clear();
    w.p.gen(ms);
    final k = w.p.king(-w.p.side);
    for (final m in ms) {
      if (mvTo(m) == k) return _mate - ply;
    }
    _order(ms, ply, 0);
    var best = -_mate + ply;
    for (var i = 0; i < ms.length; i++) {
      final m = ms[i], quiet = w.p.b[mvTo(m)] == 0;
      final v = _with(m, () {
        if (i >= 6 && depth >= 3 && quiet) {
          final r = -search(depth - 2, -alpha - 1, -alpha, ply + 1);
          if (r <= alpha) return r;
        }
        return -search(depth - 1, -beta, -alpha, ply + 1);
      });
      if (v > best) best = v;
      if (v > alpha) alpha = v;
      if (alpha >= beta) {
        if (quiet) {
          final kl = w.kill[ply & 63];
          if (kl[0] != m) {
            kl[1] = kl[0];
            kl[0] = m;
          }
          w.hist[m] = math.min(w.hist[m] + depth * depth, 1 << 22);
        }
        break;
      }
    }
    return best;
  }
}

int _avg(List<int> pool) => pool.isEmpty ? _worth[P] : pool.fold(0, (a, t) => a + _worth[t]) ~/ pool.length;

UpRes upThink(UpReq q) {
  final rnd = math.Random(q.seed), root = UpBoard(q.b, q.hid, q.side);
  var ms = root.legal();
  if (ms.isEmpty) return const UpRes(0, -_mate, 0);
  final (depth, limit, worlds) = switch (q.level) {
    <= 1 => (1, 300, 1),
    2 => (2, 700, 3),
    3 => (4, 1300, 4),
    _ => (12, 2800, 6),
  };
  if (q.level <= 1 && rnd.nextDouble() < 0.35) return UpRes(ms[rnd.nextInt(ms.length)], 0, 0);
  // lặp lại thế cũ: tránh nếu có cách khác
  final rep = <int, int>{};
  for (final m in ms) {
    if (root.hid[mvFrom(m)] == 1 || root.b[mvTo(m)] != 0) continue;
    final n = q.seen[(root.clone()..make(m, 0)).key] ?? 0;
    if (n > 0) rep[m] = n;
  }
  final hist = Int32List(1 << 14), ar = _avg(q.poolR), ab = _avg(q.poolB);
  final ws = [for (var i = 0; i < worlds; i++) _World(root.clone(), q.poolR, q.poolB, ar, ab, rnd, hist)];
  final ai = UpAi(limit);
  var res = UpRes(ms[0], 0, 0);
  try {
    for (var d = 1; d <= depth; d++) {
      final sum = {for (final m in ms) m: 0};
      for (final w in ws) {
        ai.w = w;
        var best = -_mate * 2;
        for (final m in ms) {
          final v = ai._with(m, () => -ai.search(d - 1, -_mate * 2, -(best - 160), 1));
          sum[m] = sum[m]! + v;
          if (v > best) best = v;
        }
      }
      for (final e in rep.entries) {
        sum[e.key] = sum[e.key]! - 60 * worlds * e.value * e.value;
      }
      ms = [...ms]..sort((a, b) => sum[b]!.compareTo(sum[a]!));
      res = UpRes(ms[0], sum[ms[0]]! ~/ worlds, d);
      if (res.score.abs() > _mate ~/ 2) break;
    }
  } on _Late {
    // hết giờ: dùng độ sâu đã tính xong
  }
  return res;
}
