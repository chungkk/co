// Màn chọn môn, chuyển môn và trang chơi của caro, cờ úp, cờ vây ở mọi cỡ màn hình.
import 'package:co_tuong/lite/boards.dart';
import 'package:co_tuong/lite/caro/caro.dart';
import 'package:co_tuong/lite/up/up.dart';
import 'package:co_tuong/lite/vay/vay.dart';
import 'package:co_tuong/ui/home.dart';
import 'package:co_tuong/ui/hub.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_test.dart' show setUpFonts, sizes;
import 'shot.dart';

void main() {
  setUpFonts();
  Future<CoAppState> start(WidgetTester t, Size s, [Map<String, Object> init = const {}]) async {
    t.view.physicalSize = s * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(init);
    final sp = await SharedPreferences.getInstance();
    await t.pumpWidget(CoApp(sp: sp));
    await t.pump(const Duration(milliseconds: 100));
    return t.state<CoAppState>(find.byType(CoApp));
  }

  Future<void> end(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  for (final e in sizes.entries) {
    testWidgets('chọn môn và 3 môn mới @ ${e.key}', (t) async {
      final st = await start(t, e.value);
      expect(find.byType(HubPage), findsOneWidget);
      expect(t.takeException(), isNull);
      await shot(t, 'hub-${e.key}');
      for (final id in ['up', 'caro', 'vay']) {
        st.open(hubEntries.firstWhere((x) => x.id == id));
        await t.pump();
        final g = st.lite!..vsAi = false;
        final ms = switch (g) {
          CaroGame() => [112, 113, 97, 127, 98, 111, 126],
          UpGame() => [64 | 1 << 7, 25 | 88 << 7, 58 | 49 << 7],
          _ => [40, 20, 60, 24, 56, 41, 31, 32, 22, 23],
        };
        for (final m in ms) {
          if (g is UpGame && !g.board.legal().contains(m)) break;
          g.play(m);
          await t.pump(const Duration(milliseconds: 400));
        }
        g.vsAi = true;
        g.render();
        await t.pump(const Duration(milliseconds: 400));
        expect(t.takeException(), isNull, reason: '$id @ ${e.key}');
        final board = switch (id) {
          'up' => find.byType(UpBoardView),
          'caro' => find.byType(CaroBoardView),
          _ => find.byType(VayBoardView),
        };
        final r = t.getRect(board);
        expect(r.bottom, lessThanOrEqualTo(e.value.height), reason: 'bàn cờ nằm trọn trong màn hình');
        expect(r.left >= 0 && r.right <= e.value.width, isTrue);
        await shot(t, '$id-${e.key}');
        if (g is VayGame && e.key == 'iphone') {
          g.setSize(19);
          g.vsAi = false;
          await t.pump();
          await shot(t, 'vay19-${e.key}');
        }
        st.toHub();
        await t.pump();
        await t.pump();
        expect(find.byType(HubPage), findsOneWidget);
      }
      await end(t);
    });
  }

  testWidgets('chữ hệ thống to không làm tràn', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    for (final s in [const Size(375, 667), const Size(834, 1194)]) {
      final st = await start(t, s);
      expect(t.takeException(), isNull);
      await shot(t, 'hub-chu-to-${s.width.round()}');
      for (final id in ['up', 'caro', 'vay']) {
        st.open(hubEntries.firstWhere((x) => x.id == id));
        await t.pump(const Duration(milliseconds: 400));
        expect(t.takeException(), isNull, reason: '$id $s');
        await shot(t, '$id-chu-to-${s.width.round()}');
        st.toHub();
        await t.pump();
      }
      await end(t);
    }
  });

  testWidgets('chuyển môn, nhớ môn gần nhất, dữ liệu cờ tướng cũ còn nguyên', (t) async {
    var st = await start(t, const Size(402, 874), {'cotuong.level': '5', 'cotuong.solved': '["thuc-chien:3"]'});
    await t.tap(find.byKey(const ValueKey('mon-tuong')));
    await t.pump();
    expect(find.byType(HomePage), findsOneWidget);
    expect(st.full!.level, 5);
    expect(st.full!.pzSolved, {'thuc-chien:3'});
    await t.tap(find.byTooltip('Chọn môn cờ'));
    await t.pump();
    await t.pump();
    expect(find.byType(HubPage), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mon-vua')));
    await t.pump();
    expect(find.text('Cờ Vua'), findsOneWidget);
    expect(st.full!.pos.b.length, greaterThanOrEqualTo(64));
    expect(st.full!.level, 3);
    st.toHub();
    await t.pump();
    await t.pump();
    // chạm trên bàn caro: iPhone phải chạm hai lần
    await t.ensureVisible(find.byKey(const ValueKey('mon-caro')));
    await t.tap(find.byKey(const ValueKey('mon-caro')));
    await t.pump();
    st.lite!.vsAi = false;
    final c = t.getCenter(find.byType(CaroBoardView));
    await t.tapAt(c);
    await t.pump();
    expect(st.lite!.moves, isEmpty);
    await t.tapAt(c);
    await t.pump();
    expect(st.lite!.moves, [112]);
    // luật chơi, tùy chọn mở được
    await t.tap(find.byTooltip('Tùy chọn'));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Luật chặn hai đầu'), findsOneWidget);
    await end(t);
    // mở lại app: vào thẳng môn vừa chơi
    final sp = await SharedPreferences.getInstance();
    await t.pumpWidget(CoApp(sp: sp));
    await t.pump();
    st = t.state(find.byType(CoApp));
    expect(st.lite, isA<CaroGame>());
    expect(st.lite!.moves, [112]);
    await end(t);
  });
}
