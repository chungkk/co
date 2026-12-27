import 'dart:math' as math;
import 'dart:typed_data';

import '../../engine/engine.dart' show K;
import '../../engine/xiangqi.dart' show PIECE_NAME;
import '../lite.dart';
import 'engine.dart';

/// Một quân bị bắt; [hidden] = bị bắt khi còn úp, chỉ bên bắt biết là quân gì
class UpCap {
  final int piece;
  final bool hidden;
  const UpCap(this.piece, this.hidden);
}

class UpGame extends LiteGame {
  UpGame(super.store);
  late bool han;

  /// Quân thật nằm dưới 30 chỗ úp lúc đầu ván (có dấu theo bên, 0 ở ô khác)
  Int8List deal = Int8List(90);
  Int8List truth = Int8List(90);
  UpBoard board = UpBoard.start();

  /// Mã của từng quân theo ô, để hiệu ứng trượt bám đúng quân
  List<int> ids = List.filled(90, -1);

  /// Quân bên Đỏ bắt được, quân bên Đen bắt được
  final List<UpCap> capRed = [], capBlack = [];
  int selected = -1;
  List<int> dests = const [];
  List<int> _legal = const [];
  List<(String, bool)> _keys = []; // thế sau mỗi nước, bên tới lượt có bị chiếu không
  int _calm = 0; // số nước liền không ăn, không lật

  @override
  void loadOptions() => han = store.get<bool>('han', true);
  void setHan(bool v) {
    han = v;
    store.set('han', v);
    render();
  }

  @override
  void prepare() {
    final rnd = math.Random.secure();
    deal = Int8List(90);
    for (final sd in const [1, -1]) {
      final set = [...upSet]..shuffle(rnd);
      for (var s = 0; s < 90; s++) {
        if (upStart[s] * sd > K) deal[s] = sd * set.removeLast();
      }
    }
  }

  @override
  Map<String, dynamic> extra() => {'deal': deal};
  @override
  void setExtra(Map<String, dynamic> m) {
    final d = (m['deal'] as List).cast<int>();
    for (final sd in const [1, -1]) {
      final got = [for (final x in d) if (x * sd > 0) x * sd]..sort(), want = [...upSet]..sort();
      if (got.join() != want.join()) throw const FormatException('deal');
    }
    deal = Int8List.fromList(d);
  }

  @override
  void clearBoard() {
    board = UpBoard.start();
    truth = Int8List.fromList(deal);
    ids = [for (var s = 0; s < 90; s++) board.b[s] == 0 ? -1 : s];
    capRed.clear();
    capBlack.clear();
    _keys = [(board.key, false)];
    _calm = 0;
    selected = -1;
    dests = const [];
    _legal = board.legal();
  }

  bool get inCheck => _keys.last.$2;

  @override
  String apply(int m) {
    if (!_legal.contains(m)) throw StateError('nước sai luật');
    final f = mvFrom(m), t = mvTo(m), q = board.b[t], flip = board.hid[f] == 1;
    if (q != 0) {
      final hid = board.hid[t] == 1;
      (board.side > 0 ? capRed : capBlack).add(UpCap(hid ? truth[t] : q, hid));
    }
    board.make(m, truth[f].abs());
    truth[f] = 0;
    truth[t] = 0;
    ids[t] = ids[f];
    ids[f] = -1;
    selected = -1;
    dests = const [];
    _calm = q != 0 || flip ? 0 : _calm + 1;
    final chk = board.inCheck(board.side);
    _keys.add((board.key, chk));
    _legal = board.legal();
    return chk
        ? 'check'
        : q != 0
        ? 'capture'
        : 'move';
  }

  @override
  void afterApply() {
    final mover = -board.side;
    if (_legal.isEmpty) {
      winner = mover;
      reason = inCheck ? 'Chiếu bí.' : 'Đối phương hết nước đi.';
      return;
    }
    final k = _keys.last.$1, at = [for (var i = 0; i < _keys.length; i++) if (_keys[i].$1 == k) i];
    if (at.length >= 3) {
      // bên nào chiếu ở mọi nước trong vòng lặp thì thua
      bool all(int sd) {
        var n = 0;
        for (var i = at.first + 1; i < _keys.length; i++) {
          final by = i.isOdd ? 1 : -1; // nước thứ i do bên nào đi
          if (by != sd) continue;
          if (!_keys[i].$2) return false;
          n++;
        }
        return n > 0;
      }

      final r = all(1), b = all(-1);
      if (r != b) {
        winner = r ? -1 : 1;
        reason = '${side(r ? 1 : -1)} chiếu mãi không dừng nên thua.';
      } else {
        winner = 0;
        reason = 'Thế cờ lặp lại ba lần.';
      }
    } else if (_calm >= 120) {
      winner = 0;
      reason = '60 nước liền không ăn quân, không lật quân.';
    }
  }

  void tap(int s) {
    if (!myTurn) return;
    if (s >= 0 && selected >= 0 && dests.contains(s)) {
      play(selected | s << 7);
      return;
    }
    final own = s >= 0 && board.b[s] * board.side > 0;
    selected = own && s != selected ? s : -1;
    dests = selected < 0
        ? const []
        : [
            for (final m in _legal)
              if (mvFrom(m) == selected) mvTo(m),
          ];
    if (selected >= 0 && sound) onFx?.call('select');
    render();
  }

  /// Các loại quân còn có thể đang úp của bên [sd], theo hiểu biết của bên [viewer]
  List<int> pool(int sd, int viewer) {
    final left = [...upSet];
    for (var s = 0; s < 90; s++) {
      final x = board.b[s];
      if (x * sd > K && board.hid[s] == 0) left.remove(x * sd);
    }
    for (final c in sd > 0 ? capBlack : capRed) {
      // quân bị bắt lúc còn úp: chỉ bên bắt biết
      if (!c.hidden || viewer == -sd) left.remove(c.piece.abs());
    }
    return left;
  }

  @override
  Future<int?> think(int level) async {
    final me = board.side, seen = <String, int>{};
    for (final (k, _) in _keys) {
      seen.update(k, (x) => x + 1, ifAbsent: () => 1);
    }
    // chỉ gửi những gì bên đang nghĩ được phép biết, không gửi [truth]
    final r = await worker.run(
      upThink,
      UpReq(Int8List.fromList(board.b), Uint8List.fromList(board.hid), me, pool(1, me), pool(-1, me), seen, level, math.Random().nextInt(1 << 30)),
    );
    return r?.move;
  }

  @override
  String name(int m) {
    final f = mvFrom(m), t = mvTo(m), hid = board.hid[f] == 1;
    final q = board.b[t], what = hid ? 'lật quân ở chỗ ${PIECE_NAME[board.b[f].abs()]}' : 'đi ${PIECE_NAME[board.b[f].abs()]}';
    return q == 0 ? what : '$what, ăn ${board.hid[t] == 1 ? 'quân úp' : PIECE_NAME[q.abs()]}';
  }

  @override
  String side(int s) => s > 0 ? 'Đỏ' : 'Đen';
}
