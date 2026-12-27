// Luồng chơi của caro, cờ úp, cờ vây: đấu máy, gợi ý, đi lại, lưu và mở lại ván, xin thua, tính điểm.
import 'dart:convert';

import 'package:co_tuong/game/controller.dart' show Store;
import 'package:co_tuong/lite/caro/caro.dart';
import 'package:co_tuong/lite/lite.dart';
import 'package:co_tuong/lite/up/engine.dart';
import 'package:co_tuong/lite/up/up.dart';
import 'package:co_tuong/lite/vay/vay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> until(bool Function() ok, [int seconds = 20]) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (!ok()) {
    if (DateTime.now().isAfter(end)) throw StateError('timeout');
    await Future.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences sp;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sp = await SharedPreferences.getInstance();
  });
  final fx = <String>[];
  T mk<T extends LiteGame>(T g) => g
    ..onFx = fx.add
    ..init();

  final make = <String, LiteGame Function()>{
    'caro': () => CaroGame(Store(sp, 'caro.')),
    'up': () => UpGame(Store(sp, 'coup.')),
    'vay': () => VayGame(Store(sp, 'covay.')),
  };
  int any(LiteGame g) => switch (g) {
    final CaroGame x => [for (var s = 0; s < 225; s++) if (x.can(s)) s][100],
    final UpGame x => x.board.legal().first,
    final VayGame x => [for (var s = 0; s < 81; s++) if (x.can(s)) s][30],
    _ => 0,
  };

  for (final e in make.entries) {
    test('${e.key}: đấu máy, gợi ý, đi lại, mở lại, xin thua, đổi bên', () async {
      var g = mk(e.value())..setOpponent(1);
      expect(g.myTurn, isTrue);
      g.play(any(g));
      expect(g.thinking, isTrue);
      expect(g.myTurn, isFalse);
      await until(() => g.moves.length == 2 && g.myTurn);
      await g.askHint();
      expect(g.hint, isNotNull);
      expect(g.hintText, startsWith('Gợi ý'));
      g.play(g.hint!); // gợi ý phải là nước hợp lệ
      await until(() => g.moves.length == 4);
      final ms = [...g.moves];
      g.dispose();
      g = mk(e.value()); // mở lại app
      expect(g.moves, ms);
      expect(g.level, 1);
      g.undo();
      expect(g.moves.length, 2);
      expect(g.myTurn, isTrue);
      // đi lại khi máy đang nghĩ: nước của máy bị bỏ
      g.play(any(g));
      g.undo();
      await Future.delayed(const Duration(milliseconds: 900));
      expect(g.moves.length, 2);
      g.resign();
      expect(g.winner, -1);
      expect(g.stats, [0, 1, 0]);
      expect(g.status, contains('Máy thắng'));
      g.dispose();
      g = mk(e.value());
      expect(g.winner, -1);
      g.undo(); // bỏ xin thua
      expect(g.over, isFalse);
      g.resign();
      expect(g.stats, [0, 1, 0]); // không tính hai lần
      g.setSide(-1); // cầm bên đi sau: máy đi trước
      await until(() => g.moves.length == 1 && g.myTurn);
      expect(g.canUndo, isFalse);
      g.setOpponent(0); // hai người
      g.play(any(g));
      expect(g.thinking, isFalse);
      expect(g.myTurn, isTrue);
      g.undo();
      expect(g.moves.length, 1);
      g.dispose();
      expect(() => g.undo(), returnsNormally);
    });

    test('${e.key}: ván lưu hỏng không làm app lỗi', () async {
      for (final bad in ['{"moves":[1,1,1,1]}', '{"moves":"x"}', 'hỏng', '{"moves":[99999],"n":7,"deal":[1]}']) {
        final p = {'caro': 'caro.', 'up': 'coup.', 'vay': 'covay.'}[e.key];
        await sp.setString('${p}game', bad);
        final g = mk(e.value());
        expect(g.moves, isEmpty, reason: bad);
        expect(g.myTurn, isTrue);
        g.dispose();
      }
    });
  }

  test('caro: thắng được tính, luật chặn hai đầu lưu theo ván', () async {
    final g = mk(CaroGame(Store(sp, 'caro.')))..setOpponent(0);
    for (final m in [0, 15, 1, 16, 2, 17, 3, 18, 4]) {
      g.play(m);
    }
    expect(g.winner, 1);
    expect(g.line.length, 5);
    expect(g.status, 'X thắng! Năm quân liền nhau.');
    g.undo();
    expect(g.over, isFalse);
    expect(g.line, isEmpty);
    g.setBlock(true);
    expect(g.moves, isEmpty);
    expect(jsonDecode(sp.getString('caro.game')!)['block'], isTrue);
    g.dispose();
  });

  test('cờ úp: máy không được biết quân úp; quân bắt được; lặp thế', () async {
    final g = mk(UpGame(Store(sp, 'coup.')))..setOpponent(0);
    expect(g.pool(1, 1).length, 15);
    // Pháo úp ăn Mã úp ở hàng đáy: (7,1) -> (0,1)
    final m = (7 * 9 + 1) | (1 << 7), real = g.truth[1], cannon = g.truth[7 * 9 + 1];
    g.play(m);
    expect(g.capRed.single.piece, real);
    expect(g.capRed.single.hidden, isTrue);
    expect(g.board.b[1], cannon);
    expect(g.pool(-1, 1).length, 14); // Đỏ bắt nên Đỏ biết
    expect(g.pool(-1, -1).length, 15); // Đen không biết mất quân gì
    expect(g.pool(1, -1).length, 14); // Pháo vừa lật ai cũng thấy
    g.newGame();
    // hai Tướng đi qua lại: lật Tốt giữa trước cho có đường, rồi lặp
    int k(int a, int b) => a | b << 7;
    g.play(k(85, 76));
    g.play(k(4, 13));
    for (var i = 0; i < 2; i++) {
      g.play(k(76, 85));
      g.play(k(13, 4));
      if (g.over) break;
      g.play(k(85, 76));
      if (g.over) break;
      g.play(k(4, 13));
      if (g.over) break;
    }
    expect(g.winner, 0);
    expect(g.reason, contains('ba lần'));
    g.dispose();
  });

  test('cờ úp: 40 nước máy tự đi, mở lại đúng thế', () async {
    final g = mk(UpGame(Store(sp, 'coup.')))..setOpponent(0);
    for (var i = 0; i < 40 && !g.over; i++) {
      g.play((await g.think(1))!);
    }
    final key = g.board.key, t = [...g.truth], caps = g.capRed.length + g.capBlack.length;
    g.dispose();
    final h = mk(UpGame(Store(sp, 'coup.')));
    expect(h.board.key, key);
    expect(h.truth, t);
    expect(h.capRed.length + h.capBlack.length, caps);
    expect(h.ids.where((x) => x >= 0).toSet().length, h.board.b.where((x) => x != 0).length);
    // đúng 15 quân mỗi bên khi cộng quân còn và quân bị bắt
    for (final sd in [1, -1]) {
      final all = [
        for (var s = 0; s < 90; s++)
          if (h.board.b[s] * sd > 1) (h.board.hid[s] == 1 ? h.truth[s] : h.board.b[s]) * sd,
        for (final c in sd > 0 ? h.capBlack : h.capRed) c.piece * sd,
      ]..sort();
      expect(all, [...upSet]..sort());
    }
    h.dispose();
  });

  test('cờ vây: cướp, bỏ lượt, đánh dấu quân chết, tính điểm, mở lại', () async {
    final g = mk(VayGame(Store(sp, 'covay.')))..setOpponent(0);
    int s(int r, int c) => r * 9 + c;
    for (var r = 0; r < 9; r++) {
      g.play(s(r, 2));
      g.play(s(r, 3));
    }
    g.play(s(8, 8)); // quân Đen lẻ trong đất Trắng
    g.play(s(4, 0)); // quân Trắng lẻ trong đất Đen
    g.play(-1);
    g.play(-1);
    expect(g.waiting, isTrue);
    await until(() => g.dead.contains(s(4, 0)));
    if (!g.dead.contains(s(8, 8))) g.toggleDead(s(8, 8));
    expect((g.score.black, g.score.white), (27, 54));
    g.toggleDead(s(4, 0));
    expect(g.score.black, isNot(27));
    g.toggleDead(s(4, 0));
    g.dispose();
    var h = mk(VayGame(Store(sp, 'covay.')));
    expect(h.waiting, isTrue);
    expect(h.score.black, 27);
    h.confirmScore();
    expect(h.winner, -1);
    expect(h.reason, contains('34,5'));
    h.dispose();
    h = mk(VayGame(Store(sp, 'covay.')));
    expect(h.winner, -1);
    h.undo();
    expect(h.over, isFalse);
    expect(h.waiting, isFalse);
    // cướp
    h.newGame();
    for (final m in [s(0, 1), s(0, 2), s(1, 0), s(1, 3), s(2, 1), s(2, 2), s(1, 2), s(1, 1)]) {
      h.play(m);
    }
    expect(h.board.capW, 1);
    expect(h.why(s(1, 2)), contains('cướp'));
    await h.toggleView();
    expect(h.view, isNotNull);
    h.setSize(13);
    expect(h.moves, isEmpty);
    expect(h.board.n, 13);
    h.dispose();
  });

  test('cờ vây: đấu máy tới hết ván', () async {
    final g = mk(VayGame(Store(sp, 'covay.')))..setOpponent(0);
    // cho máy tự đi cả hai bên: ván phải tự kết thúc bằng hai lần bỏ lượt
    while (!g.waiting && !g.over && g.moves.length < 200) {
      final m = (await g.think(2))!;
      if (m == LiteGame.giveUp) break;
      if (m >= 0) expect(g.can(m), isTrue);
      g.play(m);
    }
    expect(g.moves.length, lessThan(150));
    g.dispose();
  }, timeout: const Timeout(Duration(minutes: 2)));
}
