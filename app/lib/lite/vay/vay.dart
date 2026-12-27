import 'dart:math' as math;
import 'dart:typed_data';

import '../lite.dart';
import 'engine.dart';

class VayGame extends LiteGame {
  VayGame(super.store);
  late int n;
  late GoBoard board = GoBoard(n);
  late GoScore score = goScore(board, const {});
  Set<int> dead = {};

  /// Hai bên đã bỏ lượt: đang đánh dấu quân chết
  bool scoring = false;

  /// Đất ước lượng khi bấm "Xem thế trận" (-1 Trắng … 1 Đen)
  Float32List? view;
  bool viewing = false;
  final Set<String> _seen = {};
  int last = -1;

  @override
  void loadOptions() {
    n = store.get<int>('n', 9);
    if (n != 9 && n != 13 && n != 19) n = 9;
  }

  void setSize(int v) {
    if (v == n) return;
    n = v;
    store.set('n', v);
    newGame();
  }

  @override
  Map<String, dynamic> extra() => {'n': n, 'scoring': scoring, 'dead': dead.toList(), if (over && !resigned) 'done': true};

  Map<String, dynamic>? _saved;
  @override
  void setExtra(Map<String, dynamic> m) {
    n = m['n'] as int;
    if (n != 9 && n != 13 && n != 19) throw const FormatException('n');
    _saved = m;
  }

  @override
  void init() {
    super.init();
    final s = _saved;
    _saved = null;
    if (s == null || resigned || board.passes < 2) return;
    dead = (s['dead'] as List).cast<int>().where((x) => x >= 0 && x < n * n && board.col[board.pt(x)] != 0).toSet();
    score = goScore(board, dead);
    if (s['done'] == true) {
      _setResult();
    } else if (s['scoring'] == true && dead.isEmpty) {
      _markDead();
    }
    render();
  }

  @override
  void clearBoard() {
    board = GoBoard(n);
    dead = {};
    scoring = false;
    view = null;
    viewing = false;
    last = -1;
    _seen
      ..clear()
      ..add(board.key);
  }

  @override
  bool get waiting => scoring && !over;
  /// Lý do không đánh được, null = được
  String? why(int s) {
    final p = board.pt(s);
    if (board.col[p] != 0) return 'Chỗ này đã có quân.';
    if (p == board.ko) return 'Đang có cướp: phải đánh chỗ khác một nước rồi mới bắt lại được.';
    if (!board.legal(p)) return 'Đặt vào đây thì quân không còn khí nào, luật không cho.';
    if (_repeats(s)) return 'Nước này lặp lại thế cờ cũ, luật không cho.';
    return null;
  }

  bool _repeats(int s) {
    final b = GoBoard(n)
      ..copyFrom(board)
      ..play(board.pt(s));
    return _seen.contains(b.key);
  }

  bool can(int s) => myTurn && !waiting && s >= 0 && s < n * n && why(s) == null;

  @override
  String apply(int m) {
    view = null;
    if (m < 0) {
      board.play(vayPass);
      last = -1;
      return 'select';
    }
    final p = board.pt(m), k = board.capB + board.capW;
    if (!board.legal(p)) throw StateError('nước sai luật');
    board.play(p);
    _seen.add(board.key);
    last = m;
    return board.capB + board.capW > k ? 'capture' : 'move';
  }

  @override
  void afterApply() {
    if (board.passes < 2) return;
    scoring = true;
    score = goScore(board, dead);
    if (_saved == null) _markDead();
  }

  /// Máy đoán trước quân chết; người chơi chạm để sửa
  Future<void> _markDead() async {
    final at = moves.length;
    final own = await worker.run(goOwnership, GoReq(n, [...moves], vayKomi, 1500, 900, 7));
    if (own == null || !waiting || moves.length != at) return;
    final seen = <int>{};
    for (var s = 0; s < n * n; s++) {
      final p = board.pt(s), c = board.col[p];
      if (c != 1 && c != 2 || seen.contains(s)) continue;
      final g = [for (final x in board.group(p)) board.sq(x)];
      seen.addAll(g);
      final v = g.fold(0.0, (a, x) => a + own[x]) / g.length * (c == 1 ? 1 : -1);
      if (v < -0.25) dead.addAll(g);
    }
    score = goScore(board, dead);
    save();
    render();
  }

  void toggleDead(int s) {
    if (!waiting || s < 0) return;
    final p = board.pt(s);
    if (board.col[p] == 0) return;
    final g = [for (final x in board.group(p)) board.sq(x)];
    dead.contains(s) ? dead.removeAll(g) : dead.addAll(g);
    score = goScore(board, dead);
    save();
    render();
  }

  void _setResult() {
    final d = score.diff(vayKomi);
    winner = d > 0 ? 1 : -1;
    reason = 'Đen ${score.black}, Trắng ${score.white} + ${vayPts(vayKomi)}: hơn ${vayPts(d.abs())} điểm.';
  }

  void confirmScore() {
    if (!waiting) return;
    _setResult();
    finish(winner!, reason);
  }

  Future<void> toggleView() async {
    if (view != null || viewing) {
      view = null;
      viewing = false;
      render();
      return;
    }
    viewing = true;
    render();
    final at = moves.length;
    final r = await worker.run(goOwnership, GoReq(n, [...moves], vayKomi, 3000, 700, 5));
    if (!viewing) return;
    viewing = false;
    if (r != null && moves.length == at) view = r;
    render();
  }

  @override
  void setOpponent(int lv) {
    viewing = false;
    super.setOpponent(lv);
  }

  /// Đen hơn bao nhiêu điểm theo ước lượng (đã trừ điểm bù)
  double get viewLead => view!.fold(0.0, (a, x) => a + x) - vayKomi;

  @override
  Future<int?> think(int level) async {
    final ban = [
      for (var s = 0; s < n * n; s++)
        if (board.col[board.pt(s)] == 0 && board.legal(board.pt(s)) && _repeats(s)) s,
    ];
    final big = n == 9 ? 1 : (n == 13 ? 2 : 3);
    final (po, ms, cores) = switch (level) {
      1 => (60 * big, 1000, 1),
      2 => (500 * big, 1500, 1),
      3 => (5000 * big, 1500, 1),
      _ => (200000, 3000, 3),
    };
    final rnd = math.Random();
    final rs = await Future.wait([
      for (var i = 0; i < cores; i++) worker.run(goThink, GoReq(n, [...moves], vayKomi, po, ms, rnd.nextInt(1 << 30), ban)),
    ]);
    final ok = rs.whereType<GoRes>().toList();
    if (ok.isEmpty) return null;
    final v = List.filled(n * n + 1, 0), own = List.filled(n * n, 0.0);
    var win = 0.0;
    for (final r in ok) {
      win += r.win / ok.length;
      for (var i = 0; i < v.length; i++) {
        v[i] += r.visits[i];
      }
      for (var i = 0; i < own.length; i++) {
        own[i] += r.own[i] / ok.length;
      }
    }
    var best = n * n;
    for (var i = 0; i < v.length; i++) {
      if (v[i] > v[best]) best = i;
    }
    final me = board.turn == 1 ? 1 : -1;
    if (level >= 2 && moves.length > n * n ~/ 2 && win < 0.04) return LiteGame.giveUp;
    // đất đã ngã ngũ, hoặc đối thủ bỏ lượt khi mình đang hơn: bỏ lượt
    final lead = own.fold(0.0, (a, x) => a + (x > 0.3 ? 1 : (x < -0.3 ? -1 : 0))) - vayKomi;
    if (board.passes > 0 && lead * me > 0 && win > 0.75) return -1;
    if (best < n * n && moves.length > n * n ~/ 3) {
      final open = [for (var s = 0; s < n * n; s++) if (own[s].abs() < 0.8) s];
      if (own[best].abs() >= 0.9 && open.isEmpty) return -1;
    }
    return best == n * n ? -1 : best;
  }

  @override
  String name(int m) => m < 0 ? 'bỏ lượt' : 'đặt quân ở ${goName(m, n)}';
  @override
  String side(int s) => s > 0 ? 'Đen' : 'Trắng';

  @override
  String get status => waiting ? 'Chạm vào quân chết để bỏ ra khỏi bàn' : super.status;
}
