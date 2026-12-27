// Cờ caro 15×15: năm quân liền là thắng; có thể bật luật "chặn hai đầu".
// Máy: alpha-beta trên cửa sổ 5 ô, cộng tìm chuỗi "bốn" liên tiếp (VCF) để dứt điểm và để thấy đòn của đối thủ.
import 'dart:math' as math;
import 'dart:typed_data';

const int caroN = 15, caroCells = caroN * caroN;
const _dirs = [(0, 1), (1, 0), (1, 1), (1, -1)];

/// Điểm một cửa sổ chỉ có quân của một bên, theo số quân
const _val = [0, 1, 12, 90, 700, 100000];
const int _win = 1000000;

class _Win {
  final List<int> cells; // 5 ô
  final int a, b; // hai ô kề hai đầu, -1 nếu ra ngoài bàn
  const _Win(this.cells, this.a, this.b);
}

final List<_Win> _wins = () {
  final out = <_Win>[];
  int at(int r, int c) => r < 0 || c < 0 || r >= caroN || c >= caroN ? -1 : r * caroN + c;
  for (final (dr, dc) in _dirs) {
    for (var r = 0; r < caroN; r++) {
      for (var c = 0; c < caroN; c++) {
        if (at(r + 4 * dr, c + 4 * dc) < 0) continue;
        out.add(_Win([for (var k = 0; k < 5; k++) at(r + k * dr, c + k * dc)], at(r - dr, c - dc), at(r + 5 * dr, c + 5 * dc)));
      }
    }
  }
  return out;
}();

/// Các cửa sổ chứa ô (in) và các cửa sổ có ô ở ngay ngoài đầu (end)
final List<Int32List> _winsIn = [
  for (var s = 0; s < caroCells; s++)
    Int32List.fromList([
      for (var i = 0; i < _wins.length; i++)
        if (_wins[i].cells.contains(s)) i,
    ]),
];
final List<Int32List> _winsEnd = [
  for (var s = 0; s < caroCells; s++)
    Int32List.fromList([
      for (var i = 0; i < _wins.length; i++)
        if (_wins[i].a == s || _wins[i].b == s) i,
    ]),
];

final List<List<int>> _near = [
  for (var s = 0; s < caroCells; s++)
    [
      for (var r = math.max(0, s ~/ caroN - 2); r <= math.min(caroN - 1, s ~/ caroN + 2); r++)
        for (var c = math.max(0, s % caroN - 2); c <= math.min(caroN - 1, s % caroN + 2); c++)
          if (r * caroN + c != s) r * caroN + c,
    ],
];

class CaroBoard {
  final Int8List b = Int8List(caroCells); // 1 = X, -1 = O
  final bool block;
  final Int8List _cx = Int8List(_wins.length), _co = Int8List(_wins.length);
  final Int32List _near2 = Int32List(caroCells); // số quân gần mỗi ô
  int count = 0;
  int score = 0; // nhìn từ X
  int fives = 0; // >0: X đã có năm, <0: O

  CaroBoard({this.block = false});

  /// Luật chặn hai đầu: năm quân bị đối thủ đứng ở cả hai đầu thì không tính (mép bàn không tính là chặn)
  bool _dead(int i, int side) {
    if (!block) return false;
    final w = _wins[i];
    return w.a >= 0 && w.b >= 0 && b[w.a] == -side && b[w.b] == -side;
  }

  int _winScore(int i) {
    final x = _cx[i], o = _co[i];
    if (x > 0 && o > 0 || x + o == 0) return 0;
    if (x > 0) return _dead(i, 1) ? 0 : _val[x];
    return _dead(i, -1) ? 0 : -_val[o];
  }

  void _count(int i, int sign) {
    final v = _winScore(i);
    score += sign * v;
    if (v == _val[5]) fives += sign;
    if (v == -_val[5]) fives -= sign;
  }

  void _put(int s, int v) {
    final old = b[s], d = v == 0 ? -1 : 1, side = v == 0 ? old : v;
    final a = _winsIn[s], e = _winsEnd[s];
    for (final i in a) {
      _count(i, -1);
      if (side > 0) {
        _cx[i] += d;
      } else {
        _co[i] += d;
      }
    }
    if (block) {
      for (final i in e) {
        _count(i, -1);
      }
    }
    b[s] = v;
    for (final i in a) {
      _count(i, 1);
    }
    if (block) {
      for (final i in e) {
        _count(i, 1);
      }
    }
    for (final n in _near[s]) {
      _near2[n] += d;
    }
    count += d;
  }

  void play(int s, int side) => _put(s, side);
  void undo(int s) => _put(s, 0);

  bool get full => count == caroCells;

  /// Năm quân thắng (để tô sáng), rỗng nếu chưa ai thắng
  List<int> winLine() {
    final out = <int>{};
    for (var i = 0; i < _wins.length; i++) {
      if (_winScore(i).abs() == _val[5]) out.addAll(_wins[i].cells);
    }
    return out.toList();
  }

  /// Ô trống mà [side] đánh vào là có năm quân; tối đa [max] ô
  List<int> fiveSpots(int side, [int max = 9]) {
    final own = side > 0 ? _cx : _co, opp = side > 0 ? _co : _cx, out = <int>[];
    for (var i = 0; i < _wins.length; i++) {
      if (own[i] != 4 || opp[i] != 0 || _dead(i, side)) continue;
      for (final s in _wins[i].cells) {
        if (b[s] == 0 && !out.contains(s)) out.add(s);
      }
      if (out.length >= max) break;
    }
    return out;
  }

  /// Độ hấp dẫn của ô: cộng thế công của mình và thế thủ
  int attract(int s, int side) {
    var mine = 0, his = 0;
    final own = side > 0 ? _cx : _co, opp = side > 0 ? _co : _cx;
    for (final i in _winsIn[s]) {
      final m = own[i], h = opp[i];
      if (h == 0 && !_dead(i, side)) mine += _val[m + 1] - _val[m];
      if (m == 0 && h > 0 && !_dead(i, -side)) his += _val[h + 1] - _val[h];
    }
    return mine * 2 + his * 2 - his ~/ 4;
  }

  List<int> candidates(int side, int max) {
    if (count == 0) return [caroCells ~/ 2];
    final all = <(int, int)>[];
    for (var s = 0; s < caroCells; s++) {
      if (b[s] == 0 && _near2[s] > 0) all.add((attract(s, side), s));
    }
    if (all.isEmpty) {
      return [for (var s = 0; s < caroCells; s++) if (b[s] == 0) s].take(max).toList();
    }
    all.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final x in all.take(max)) x.$2];
  }

  /// Nước tạo ra một "bốn" (đe dọa thắng ngay)
  List<int> _fourMoves(int side) {
    final own = side > 0 ? _cx : _co, opp = side > 0 ? _co : _cx, out = <int>{};
    for (var i = 0; i < _wins.length; i++) {
      if (own[i] != 3 || opp[i] != 0 || _dead(i, side)) continue;
      for (final s in _wins[i].cells) {
        if (b[s] == 0) out.add(s);
      }
    }
    return out.toList();
  }
}

class CaroReq {
  final List<int> moves;
  final bool block;
  final int level; // 1..4
  final int seed;
  const CaroReq(this.moves, this.block, this.level, this.seed);
}

class CaroRes {
  final int move, score, depth;
  const CaroRes(this.move, this.score, this.depth);
}

class CaroAi {
  final CaroBoard bd;
  final Stopwatch _sw = Stopwatch()..start();
  int limitMs, nodes = 0, _vcfNodes = 0;
  CaroAi(this.bd, this.limitMs);

  bool get _late => (nodes & 63) == 0 && _sw.elapsedMilliseconds > limitMs;

  /// Chuỗi bốn liên tiếp dẫn tới thắng. Trả về nước đầu, -1 nếu không có.
  int vcf(int side, int depth, [int budget = 6000]) {
    _vcfNodes = budget;
    return _vcf(side, depth);
  }

  int _vcf(int side, int depth) {
    final w = bd.fiveSpots(side, 1);
    if (w.isNotEmpty) return w[0];
    final threat = bd.fiveSpots(-side, 2);
    if (threat.length > 1 || depth <= 0) return -1;
    var ms = bd._fourMoves(side);
    if (threat.isNotEmpty) ms = ms.contains(threat[0]) ? threat : const [];
    for (final m in ms) {
      if (--_vcfNodes <= 0) return -1;
      bd.play(m, side);
      final spots = bd.fiveSpots(side, 2);
      var ok = spots.length > 1;
      if (ok) ok = bd.fiveSpots(-side, 1).isEmpty;
      if (!ok && spots.length == 1) {
        bd.play(spots[0], -side);
        // ô chặn có thể tự cho đối thủ năm quân
        ok = (side > 0 ? bd.fives >= 0 : bd.fives <= 0) && _vcf(side, depth - 1) >= 0;
        bd.undo(spots[0]);
      }
      bd.undo(m);
      if (ok) return m;
    }
    return -1;
  }

  int _eval(int side) => side * bd.score + 40;

  int _search(int side, int depth, int alpha, int beta, int ply) {
    nodes++;
    if (_late) throw const _Timeout();
    if (bd.fives != 0) return bd.fives * side > 0 ? _win - ply : -_win + ply;
    if (bd.full) return 0;
    if (bd.fiveSpots(side, 1).isNotEmpty) return _win - ply - 1;
    final must = bd.fiveSpots(-side, 2);
    if (must.length > 1) return -_win + ply + 2;
    if (depth <= 0 && must.isEmpty) {
      if (vcf(side, 6, 60) >= 0) return _win - ply - 7;
      return _eval(side);
    }
    if (ply > 24) return _eval(side);
    final ms = must.isNotEmpty ? must : bd.candidates(side, depth >= 3 ? 14 : 10);
    var best = -_win * 2;
    for (final m in ms) {
      bd.play(m, side);
      final int v;
      try {
        v = -_search(-side, depth - 1, -beta, -alpha, ply + 1);
      } finally {
        bd.undo(m);
      }
      if (v > best) best = v;
      if (v > alpha) alpha = v;
      if (alpha >= beta) break;
    }
    return best;
  }

  CaroRes best(int side, int maxDepth) {
    final win = bd.fiveSpots(side, 1);
    if (win.isNotEmpty) return CaroRes(win[0], _win, 1);
    final must = bd.fiveSpots(-side);
    if (must.length == 1) return CaroRes(must[0], 0, 1);
    if (maxDepth > 2) {
      final v = vcf(side, 14, 20000);
      if (v >= 0) return CaroRes(v, _win - 14, 14);
    }
    var ms = must.isNotEmpty ? must : bd.candidates(side, maxDepth > 2 ? 20 : 12);
    var res = CaroRes(ms[0], 0, 0);
    try {
      for (var d = 1; d <= maxDepth; d++) {
        var alpha = -_win * 2, cur = ms[0];
        final sc = <int, int>{};
        for (final m in ms) {
          bd.play(m, side);
          try {
            final v = -_search(-side, d - 1, -_win * 2, -alpha, 1);
            sc[m] = v;
            if (v > alpha) {
              alpha = v;
              cur = m;
            }
          } finally {
            bd.undo(m);
          }
        }
        res = CaroRes(cur, alpha, d);
        if (alpha.abs() > _win ~/ 2) break;
        ms = [...ms]..sort((a, b) => sc[b]!.compareTo(sc[a]!));
      }
    } on _Timeout {
      // hết giờ: dùng kết quả của độ sâu trước
    }
    return res;
  }
}

class _Timeout implements Exception {
  const _Timeout();
}

CaroRes caroThink(CaroReq q) {
  final bd = CaroBoard(block: q.block);
  var side = 1;
  for (final m in q.moves) {
    bd.play(m, side);
    side = -side;
  }
  final rnd = math.Random(q.seed);
  if (bd.count == 1) {
    // nước đáp đầu tiên: sát quân kia, chọn ngẫu nhiên cho đỡ lặp ván
    final s = q.moves[0], r = s ~/ caroN, c = s % caroN;
    final ms = [
      for (final (dr, dc) in const [(0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)])
        if (r + dr >= 0 && r + dr < caroN && c + dc >= 0 && c + dc < caroN) (r + dr) * caroN + c + dc,
    ];
    return CaroRes(ms[rnd.nextInt(ms.length)], 0, 0);
  }
  if (q.level <= 1 && bd.fiveSpots(side, 1).isEmpty && rnd.nextDouble() < 0.4) {
    final ms = bd.candidates(side, 8);
    return CaroRes(ms[rnd.nextInt(ms.length)], 0, 0);
  }
  final (depth, ms) = switch (q.level) {
    <= 1 => (1, 300),
    2 => (2, 600),
    3 => (4, 1200),
    _ => (12, 2500),
  };
  return CaroAi(bd, ms).best(side, depth);
}

/// Tên ô: cột chữ, hàng số tính từ dưới lên
String caroName(int s) => '${'ABCDEFGHIJKLMNO'[s % caroN]}${caroN - s ~/ caroN}';
