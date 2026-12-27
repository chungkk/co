// Giao diện cờ vua ở mọi cỡ màn hình, thêm bảng phong cấp và màn xếp thế.
import 'package:co_tuong/game/controller.dart';
import 'package:co_tuong/game/game_def.dart';
import 'package:co_tuong/ui/home.dart';
import 'package:co_tuong/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_test.dart' show layoutAll, setUpFonts;
import 'shot.dart';

void main() {
  setUpFonts();
  setUp(() => setGame(gameDefs[1]));
  tearDown(() => setGame(gameDefs[0]));
  layoutAll('vua-');

  testWidgets('phong cấp chạm trên bàn cờ, xếp thế', (tester) async {
    tester.view.physicalSize = const Size(402, 874) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    late GameController g;
    await tester.runAsync(() async {
      g = GameController(Store(await SharedPreferences.getInstance()));
      await g.init();
      await g.setMode(Mode.analysis);
      g.an.on = false;
      g.anImport('8/P5k1/8/8/8/8/8/4K2R w K - 0 1');
    });
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(Brightness.light), home: HomePage(g: g)));
    g.tapSquare(8);
    g.tapSquare(0);
    await tester.pump();
    await shot(tester, 'vua-phong-cap');
    await tester.tap(find.byKey(const ValueKey('phong-2')));
    await tester.pump(const Duration(seconds: 1));
    expect(g.pos.b[0], 2);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async => g.dispose());
  });
}
