// Cờ vây 9×9, 13×13, 19×19. Luật tính diện tích (Trung Quốc), cấm tự sát, cấm lặp thế cờ.
// Máy: MCTS với RAVE, ván thử có theo dõi quân bị bắt và mẫu 3×3 quanh nước vừa đi.
import 'dart:math' as math;
import 'dart:typed_data';

const int vayPass = -1;
const double vayKomi = 7.5;

/// Số điểm viết kiểu Việt: 7,5
String vayPts(double x) => x.toString().replaceFirst('.', ',');
const int _wall = 3; // 0 trống, 1 Đen, 2 Trắng, 3 ngoài bàn

/// Bàn cờ có viền để khỏi kiểm tra mép; tọa độ trong: (r+1)*(n+2)+(c+1)
class GoBoard {
  final int n, w;
  final Uint8List col;
  final Int32List _head, _next, _pl, _sum, _sq, _cnt; // khí giả: số, tổng, tổng bình phương của ô khí
  final Int32List empty, _at;
  int nEmpty = 0, ko = 0, last = 0, last2 = 0, passes = 0;
  int turn = 1;
  int capB = 0, capW = 0; // số quân Đen bắt được, Trắng bắt được
  late final Int32List d4 = Int32List.fromList([1, -1, w, -w]);
  late final Int32List d8 = Int32List.fromList([-w, 1, w, -1, -w + 1, w + 1, w - 1, -w - 1]);

  GoBoard(this.n)
    : w = n + 2,
      col = Uint8List((n + 2) * (n + 2)),
      _head = Int32List((n + 2) * (n + 2)),
      _next = Int32List((n + 2) * (n + 2)),
      _pl = Int32List((n + 2) * (n + 2)),
      _sum = Int32List((n + 2) * (n + 2)),
      _sq = Int32List((n + 2) * (n + 2)),
      _cnt = Int32List((n + 2) * (n + 2)),
      empty = Int32List(n * n),
      _at = Int32List((n + 2) * (n + 2)) {
    for (var i = 0; i < col.length; i++) {
      final r = i ~/ w, c = i % w;
      if (r == 0 || c == 0 || r > n || c > n) {
        col[i] = _wall;
      } else {
        _at[i] = nEmpty;
        empty[nEmpty++] = i;
      }
    }
  }

  void copyFrom(GoBoard o) {
    col.setAll(0, o.col);
    _head.setAll(0, o._head);
    _next.setAll(0, o._next);
    _pl.setAll(0, o._pl);
    _sum.setAll(0, o._sum);
    _sq.setAll(0, o._sq);
    _cnt.setAll(0, o._cnt);
    empty.setAll(0, o.empty);
    _at.setAll(0, o._at);
    nEmpty = o.nEmpty;
    ko = o.ko;
    last = o.last;
    last2 = o.last2;
    passes = o.passes;
    turn = o.turn;
    capB = o.capB;
    capW = o.capW;
  }

  int pt(int s) => (s ~/ n + 1) * w + s % n + 1;
  int sq(int p) => (p ~/ w - 1) * n + p % w - 1;

  bool _atari(int h) => _pl[h] * _sq[h] == _sum[h] * _sum[h];
  int _theLib(int h) => _sum[h] ~/ _pl[h];

  void _lib(int h, int p, int sign) {
    _pl[h] += sign;
    _sum[h] += sign * p;
    _sq[h] += sign * p * p;
  }

  void _setEmpty(int p) {
    col[p] = 0;
    _at[p] = nEmpty;
    empty[nEmpty++] = p;
  }

  void _takeEmpty(int p) {
    final i = _at[p], e = empty[--nEmpty];
    empty[i] = e;
    _at[e] = i;
  }

  void _merge(int a, int b) {
    if (_cnt[a] < _cnt[b]) {
      final t = a;
      a = b;
      b = t;
    }
    var x = b;
    do {
      _head[x] = a;
      x = _next[x];
    } while (x != b);
    final t = _next[a];
    _next[a] = _next[b];
    _next[b] = t;
    _pl[a] += _pl[b];
    _sum[a] += _sum[b];
    _sq[a] += _sq[b];
    _cnt[a] += _cnt[b];
  }

  int _capture(int h) {
    var x = h, k = 0;
    // gỡ quân trước rồi mới trả khí, để không đọc nhầm nhóm đang gỡ
    final st = <int>[];
    do {
      st.add(x);
      x = _next[x];
    } while (x != h);
    for (final s in st) {
      _setEmpty(s);
      k++;
    }
    for (final s in st) {
      for (final d in d4) {
        final c = col[s + d];
        if (c == 1 || c == 2) _lib(_head[s + d], s, 1);
      }
    }
    return k;
  }

  bool legal(int p, [int? side]) {
    if (p == vayPass) return true;
    if (col[p] != 0 || p == ko) return false;
    final me = side ?? turn;
    for (final d in d4) {
      final c = col[p + d];
      if (c == 0) return true;
      if (c == _wall) continue;
      final at = _atari(_head[p + d]);
      if (c == me ? !at : at) return true;
    }
    return false;
  }

  /// Mắt thật của [me] (đơn giản): lấp vào là tự hại
  bool eye(int p, int me) {
    for (final d in d4) {
      final c = col[p + d];
      if (c != me && c != _wall) return false;
    }
    var bad = 0, wall = 0;
    for (var i = 4; i < 8; i++) {
      final c = col[p + d8[i]];
      if (c == _wall) {
        wall = 1;
      } else if (c == 3 - me) {
        bad++;
      }
    }
    return bad + wall < 2;
  }

  void play(int p) {
    last2 = last;
    ko = 0;
    if (p == vayPass) {
      last = 0;
      passes++;
      turn = 3 - turn;
      return;
    }
    passes = 0;
    final me = turn, op = 3 - me;
    var eyeLike = true;
    for (final d in d4) {
      final c = col[p + d];
      if (c == 0 || c == me) eyeLike = false;
    }
    _takeEmpty(p);
    col[p] = me;
    _head[p] = p;
    _next[p] = p;
    _cnt[p] = 1;
    _pl[p] = _sum[p] = _sq[p] = 0;
    for (final d in d4) {
      final c = col[p + d];
      if (c == 0) {
        _lib(p, p + d, 1);
      } else if (c != _wall) {
        _lib(_head[p + d], p, -1);
      }
    }
    for (final d in d4) {
      if (col[p + d] == me && _head[p + d] != _head[p]) _merge(_head[p + d], _head[p]);
    }
    var got = 0, at = 0;
    for (final d in d4) {
      final q = p + d;
      if (col[q] == op && _pl[_head[q]] == 0) {
        at = q;
        got += _capture(_head[q]);
      }
    }
    if (me == 1) {
      capB += got;
    } else {
      capW += got;
    }
    if (got == 1 && eyeLike) ko = at;
    last = p;
    turn = op;
  }

  /// Diện tích Đen − Trắng khi mọi vùng trống đã rõ chủ (cuối ván thử)
  int quickArea([Int32List? own]) {
    var v = 0;
    for (var r = 1; r <= n; r++) {
      for (var c = 1; c <= n; c++) {
        final p = r * w + c;
        var o = col[p];
        if (o == 0) {
          var a = 0;
          for (final d in d4) {
            final x = col[p + d];
            if (x != _wall) a |= x == 0 ? 0 : x;
          }
          o = a == 3 ? 0 : a;
        }
        final k = o == 1 ? 1 : (o == 2 ? -1 : 0);
        v += k;
        if (own != null) own[p] += k;
      }
    }
    return v;
  }

  List<int> group(int p) {
    final out = <int>[];
    var x = p;
    do {
      out.add(x);
      x = _next[x];
    } while (x != p);
    return out;
  }

  /// Thế cờ dạng chuỗi, để cấm lặp
  String get key => String.fromCharCodes([for (var s = 0; s < n * n; s++) 48 + col[pt(s)]]);
}

class GoRng {
  int _s;
  GoRng(int seed) : _s = (seed * 2654435761 + 88172645) & 0x7fffffff | 1;
  int next(int n) {
    _s ^= (_s << 13) & 0xffffffff;
    _s ^= _s >> 17;
    _s ^= (_s << 5) & 0xffffffff;
    return _s % n;
  }
}

/// Mẫu 3×3 của MoGo: hane, cắt, ép sát mép
bool _pattern(GoBoard b, int p, int me) {
  final c = b.col, w = b.w, op = 3 - me;
  final e = [c[p - w], c[p + 1], c[p + w], c[p - 1]];
  final x = [c[p - w + 1], c[p + w + 1], c[p + w - 1], c[p - w - 1]]; // góc giữa e[i] và e[i+1]
  for (var i = 0; i < 4; i++) {
    final a = e[i], r = e[(i + 1) & 3], o = e[(i + 2) & 3], l = e[(i + 3) & 3], xr = x[i], xl = x[(i + 3) & 3];
    if (a == _wall) {
      // mép bàn
      if (o == 1 || o == 2) {
        if (r != 0 && r != _wall && r == o || l != 0 && l != _wall && l == o) return true;
        if (r == 3 - o || l == 3 - o) return true;
      }
      continue;
    }
    if (a == op) {
      // hane
      if (r == 0 && l == 0 && o == 0 && (xr == me || xl == me)) return true;
      // cắt
      if (r == op && xr != op && o != op && l != op) return true;
    }
    if (a == me && r == op && o == 0 && l == 0 && xr == op) return true;
    // hai quân đối diện khác màu / cùng màu, ở giữa là chỗ cắt
    if ((a == 1 || a == 2) && a == o && r == 3 - a && l == 3 - a) return true;
  }
  return false;
}

class GoPlayout {
  final GoRng rng;
  final List<int> _c = [];
  GoPlayout(this.rng);

  int _pick(GoBoard b) {
    final me = b.turn, l = b.last;
    if (l > 0) {
      _c.clear();
      // bắt quân đang nguy, cứu quân mình đang nguy quanh nước vừa đi
      if (b.col[l] == 3 - me && b._atari(b._head[l])) _c.add(b._theLib(b._head[l]));
      for (final d in b.d4) {
        final q = l + d;
        if (b.col[q] != me) continue;
        final h = b._head[q];
        if (!b._atari(h)) continue;
        // bắt quân đang vây
        var x = h;
        do {
          for (final e in b.d4) {
            if (b.col[x + e] == 3 - me && b._atari(b._head[x + e])) _c.add(b._theLib(b._head[x + e]));
          }
          x = b._next[x];
        } while (x != h);
        final lib = b._theLib(h);
        var free = 0;
        for (final e in b.d4) {
          final k = b.col[lib + e];
          if (k == 0) free++;
          if (k == me && b._head[lib + e] != h && !b._atari(b._head[lib + e])) free += 2;
        }
        if (free >= 2) _c.add(lib);
      }
      if (_c.isNotEmpty) {
        final p = _c[rng.next(_c.length)];
        if (b.legal(p)) return p;
      }
      _c.clear();
      for (final d in b.d8) {
        final p = l + d;
        if (b.col[p] == 0 && b.legal(p) && _pattern(b, p, me) && !_selfAtari(b, p, me)) _c.add(p);
      }
      if (_c.isNotEmpty) return _c[rng.next(_c.length)];
    }
    final k = b.nEmpty;
    if (k == 0) return vayPass;
    final s = rng.next(k);
    var weak = vayPass;
    for (var i = 0; i < k; i++) {
      final p = b.empty[(s + i) % k];
      if (b.eye(p, me) || !b.legal(p)) continue;
      if (_selfAtari(b, p, me)) {
        if (weak == vayPass) weak = p;
        continue;
      }
      return p;
    }
    return weak;
  }

  /// Tự đưa một nhóm từ hai quân trở lên vào thế bị bắt
  static bool _selfAtari(GoBoard b, int p, int me) {
    var lib = 0, big = 0;
    for (final d in b.d4) {
      final c = b.col[p + d];
      if (c == 0) {
        lib++;
      } else if (c == me) {
        final h = b._head[p + d];
        big += b._cnt[h];
        if (!b._atari(h)) {
          // nhóm bạn còn khí khác ngoài p
          final pl = b._pl[h], q = (b._sum[h] / pl);
          if (pl > 2 || q != p) lib += b._pl[h] > 2 ? 2 : 1;
        }
      } else if (c == 3 - me && b._atari(b._head[p + d])) {
        return false;
      }
    }
    return lib < 2 && big >= 2;
  }

  /// Đánh tới hết ván; [seen] ghi bên đầu tiên đi vào từng ô (cho RAVE)
  int run(GoBoard b, Uint8List? seen, [Int32List? own]) {
    var lim = b.n * b.n * 3;
    while (b.passes < 2 && lim-- > 0) {
      final p = _pick(b);
      if (seen != null && p > 0 && seen[p] == 0) seen[p] = b.turn;
      b.play(p);
    }
    return b.quickArea(own);
  }
}

class _Node {
  final int move;
  _Node? child, sib;
  double wins = 0, rw = 0; // nhìn từ bên vừa đi nước này
  int n = 0, rn = 0;
  bool open = false;
  _Node(this.move);
}

class GoReq {
  final int n;
  final List<int> moves; // ô 0..n²-1, -1 = bỏ lượt
  final double komi;
  final int playouts, ms, seed;
  final List<int> banned; // ô bị cấm vì lặp thế
  const GoReq(this.n, this.moves, this.komi, this.playouts, this.ms, this.seed, [this.banned = const []]);
}

class GoRes {
  /// Số lần thử mỗi ô (chỉ số cuối = bỏ lượt)
  final Int32List visits;
  final int playouts;
  final double win; // tỉ lệ thắng của bên tới lượt
  final Float32List own; // -1 Trắng … 1 Đen
  const GoRes(this.visits, this.playouts, this.win, this.own);
}

GoBoard goReplay(int n, List<int> moves) {
  final b = GoBoard(n);
  for (final m in moves) {
    b.play(m < 0 ? vayPass : b.pt(m));
  }
  return b;
}

// ignore_for_file: library_private_types_in_public_api
class GoMcts {
  final GoBoard root;
  final double komi;
  final GoPlayout po;
  final GoBoard b;
  final Uint8List _seen;
  final Int32List _own;
  final _Node top = _Node(vayPass);
  final Set<int> banned;
  int done = 0, _black = 0;

  GoMcts(this.root, this.komi, int seed, this.banned)
    : po = GoPlayout(GoRng(seed)),
      b = GoBoard(root.n),
      _seen = Uint8List(root.col.length),
      _own = Int32List(root.col.length) {
    _expand(top, root, true);
  }

  void _expand(_Node nd, GoBoard b, [bool isRoot = false]) {
    nd.open = true;
    final me = b.turn, n = b.n;
    _Node? tail;
    final s0 = b.nEmpty == 0 ? 0 : po.rng.next(b.nEmpty);
    void add(_Node c) {
      if (tail == null) {
        nd.child = c;
      } else {
        tail!.sib = c;
      }
      tail = c;
    }

    for (var i = 0; i < b.nEmpty; i++) {
      final p = b.empty[(s0 + i) % b.nEmpty];
      if (b.eye(p, me) || !b.legal(p) || isRoot && banned.contains(p)) continue;
      final c = _Node(p);
      // kiến thức sẵn có, tính như vài ván thử RAVE
      var g = 0.0, k = 0;
      if (GoPlayout._selfAtari(b, p, me)) k += 12;
      if (b.last > 0) {
        final dr = (p ~/ b.w - b.last ~/ b.w).abs(), dc = (p % b.w - b.last % b.w).abs(), d = dr + dc;
        if (d <= 3) {
          g += 5 - d;
          k += 5 - d;
        }
        if (dr <= 1 && dc <= 1 && _pattern(b, p, me)) {
          g += 6;
          k += 6;
        }
      }
      for (final d in b.d4) {
        final x = b.col[p + d];
        if ((x == 1 || x == 2) && b._atari(b._head[p + d])) {
          g += x == me ? 6 : 14;
          k += x == me ? 8 : 14;
          break;
        }
      }
      final r = p ~/ b.w, q = p % b.w, line = math.min(math.min(r, n + 1 - r), math.min(q, n + 1 - q));
      var near = false;
      for (var a = -2; a <= 2 && !near; a++) {
        for (var e = -2; e <= 2; e++) {
          final y = r + a, z = q + e;
          if (y < 1 || z < 1 || y > n || z > n) continue;
          if (b.col[y * b.w + z] != 0) {
            near = true;
            break;
          }
        }
      }
      if (!near) {
        if (line == 1) k += 14;
        if (line == 2) k += 7;
        if (line == 3 || line == 4) {
          g += n > 9 ? 11 : 6;
          k += n > 9 ? 11 : 6;
        }
      }
      c
        ..rw = g + 5
        ..rn = k + 10;
      add(c);
    }
    // bỏ lượt: chỉ xét khi còn ít nước hoặc đối thủ vừa bỏ lượt
    if (nd.child == null || b.passes > 0 || b.nEmpty < n * n ~/ 4) {
      add(
        _Node(vayPass)
          ..rw = 2
          ..rn = 10,
      );
    }
  }

  void one() {
    b.copyFrom(root);
    _seen.fillRange(0, _seen.length, 0);
    final path = <_Node>[top];
    var nd = top;
    while (nd.open && nd.child != null && b.passes < 2) {
      final lg = math.log(nd.n + 1);
      _Node? pick;
      var bs = -1.0;
      for (var c = nd.child; c != null; c = c.sib) {
        final beta = c.rn / (c.rn + c.n + c.n * c.rn / 900.0);
        final q = c.n == 0 ? 0.0 : c.wins / c.n, r = c.rw / c.rn;
        final u = (1 - beta) * q + beta * r + 0.22 * math.sqrt(lg / (c.n + 4));
        if (u > bs) {
          bs = u;
          pick = c;
        }
      }
      nd = pick!;
      if (nd.move > 0 && _seen[nd.move] == 0) _seen[nd.move] = b.turn;
      b.play(nd.move);
      path.add(nd);
      if (!nd.open && nd.n >= 6 && b.passes < 2) _expand(nd, b);
    }
    final area = po.run(b, _seen, _own);
    if (area > komi) _black++;
    // thắng là chính, cộng chút điểm cách biệt để khi đã thắng rõ máy vẫn đi nước có lợi
    final m = ((area - komi) / (root.n * 5)).clamp(-1.0, 1.0), rb = (area > komi ? 0.85 : 0.0) + 0.075 * (m + 1);
    var side = root.turn; // bên đi ở nút con của path[i]
    for (var i = 0; i < path.length; i++) {
      final x = path[i];
      final got = side == 1 ? rb : 1 - rb;
      x.n++;
      // x.wins: nhìn từ bên vừa đi nước x (ngược với side)
      x.wins += 1 - got;
      for (var c = x.child; c != null; c = c.sib) {
        if (c.move > 0 && _seen[c.move] == side) {
          c.rn++;
          c.rw += got;
        }
      }
      side = 3 - side;
    }
    done++;
  }

  GoRes result() {
    final n = root.n, v = Int32List(n * n + 1), own = Float32List(n * n);
    for (var c = top.child; c != null; c = c.sib) {
      v[c.move < 0 ? n * n : root.sq(c.move)] = c.n;
    }
    for (var s = 0; s < n * n; s++) {
      own[s] = done == 0 ? 0 : _own[root.pt(s)] / done;
    }
    return GoRes(v, done, done == 0 ? 0.5 : (root.turn == 1 ? _black : done - _black) / done, own);
  }
}

GoRes goThink(GoReq q) {
  final sw = Stopwatch()..start(), r = goReplay(q.n, q.moves)..passes = q.moves.isNotEmpty && q.moves.last < 0 ? 1 : 0;
  final t = GoMcts(r, q.komi, q.seed, {for (final s in q.banned) r.pt(s)});
  while (t.done < q.playouts) {
    t.one();
    if ((t.done & 15) == 0 && sw.elapsedMilliseconds > q.ms) break;
  }
  return t.result();
}

/// Đánh thử từ thế hiện tại để đoán đất của ai (dùng khi tính điểm)
Float32List goOwnership(GoReq q) {
  final r = goReplay(q.n, q.moves)..passes = 0, b = GoBoard(q.n), po = GoPlayout(GoRng(q.seed)), own = Int32List(r.col.length);
  final sw = Stopwatch()..start();
  var k = 0;
  while (k < q.playouts && sw.elapsedMilliseconds < q.ms) {
    b.copyFrom(r);
    if (k.isOdd) b.turn = 3 - b.turn;
    po.run(b, null, own);
    k++;
  }
  return Float32List.fromList([for (var s = 0; s < q.n * q.n; s++) own[r.pt(s)] / math.max(1, k)]);
}

class GoScore {
  /// 1 đất Đen, 2 đất Trắng, 0 chung; theo ô
  final List<int> owner;
  final int black, white;
  const GoScore(this.owner, this.black, this.white);
  double diff(double komi) => black - white - komi; // > 0: Đen thắng
}

/// Tính diện tích sau khi bỏ các quân chết
GoScore goScore(GoBoard b, Set<int> dead) {
  final n = b.n, col = [for (var s = 0; s < n * n; s++) dead.contains(s) ? 0 : b.col[b.pt(s)]], own = [...col], seen = List.filled(n * n, false);
  List<int> nb(int s) => [if (s >= n) s - n, if (s < n * (n - 1)) s + n, if (s % n > 0) s - 1, if (s % n < n - 1) s + 1];
  for (var s = 0; s < n * n; s++) {
    if (col[s] != 0 || seen[s]) continue;
    final st = [s], reg = <int>[];
    var edge = 0;
    seen[s] = true;
    while (st.isNotEmpty) {
      final x = st.removeLast();
      reg.add(x);
      for (final y in nb(x)) {
        if (col[y] != 0) {
          edge |= col[y];
        } else if (!seen[y]) {
          seen[y] = true;
          st.add(y);
        }
      }
    }
    for (final x in reg) {
      own[x] = edge == 3 ? 0 : edge;
    }
  }
  return GoScore(own, own.where((x) => x == 1).length, own.where((x) => x == 2).length);
}

/// Tên ô kiểu quốc tế: cột chữ bỏ I, hàng số từ dưới lên
String goName(int s, int n) => s < 0 ? 'bỏ lượt' : '${'ABCDEFGHJKLMNOPQRST'[s % n]}${n - s ~/ n}';
