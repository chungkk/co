import 'dart:math' as math;

import '../lite.dart';
import 'engine.dart';

class CaroGame extends LiteGame {
  CaroGame(super.store);
  late bool block;
  late CaroBoard board = CaroBoard(block: block);
  List<int> line = const [];

  @override
  void loadOptions() => block = store.get<bool>('block', false);

  void setBlock(bool v) {
    if (v == block) return;
    block = v;
    store.set('block', v);
    newGame();
  }

  @override
  Map<String, dynamic> extra() => {'block': block};
  @override
  void setExtra(Map<String, dynamic> m) => block = m['block'] as bool? ?? block;

  @override
  void clearBoard() {
    board = CaroBoard(block: block);
    line = const [];
  }

  bool can(int s) => myTurn && s >= 0 && s < caroCells && board.b[s] == 0;

  @override
  String apply(int m) {
    if (board.b[m] != 0) throw StateError('ô đã có quân');
    board.play(m, turn);
    if (board.fives != 0) {
      winner = turn;
      line = board.winLine();
      reason = 'Năm quân liền nhau.';
    } else if (board.full) {
      winner = 0;
      reason = 'Bàn đã kín.';
    }
    return 'move';
  }

  @override
  Future<int?> think(int level) async =>
      (await worker.run(caroThink, CaroReq([...moves], block, level, math.Random().nextInt(1 << 30))))?.move;

  @override
  String name(int m) => 'đánh vào ô ${caroName(m)}';
  @override
  String side(int s) => s > 0 ? 'X' : 'O';
}
