// Học khai cuộc, phòng phân tích, tua/tự phát ván, sao lưu.
import 'dart:convert';
import 'dart:io';

import 'package:co_tuong/engine/engine.dart';
import 'package:co_tuong/engine/engine_service.dart';
import 'package:co_tuong/engine/xiangqi.dart' show R;
import 'package:co_tuong/game/controller.dart';
import 'package:co_tuong/game/notation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> waitFor(bool Function() cond, {int seconds = 20}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (!cond()) {
    if (DateTime.now().isAfter(end)) throw StateError('timeout');
    await Future.delayed(const Duration(milliseconds: 20));
  }
}

int moveNamed(Pos p, String name) => p.legalMoves().firstWhere((m) => p.moveName(m) == name);
void play(GameController g, int m) {
  g.tapSquare(m & 127);
  g.tapSquare(m >> 7);
}

/// Đi hết biến đang luyện; đi sai một lần ở nước đầu nếu [slip]
Future<void> runDrill(GameController g, {bool slip = false}) async {
  while (g.cs.drill != null) {
    await waitFor(() => g.state == 'user' || g.cs.drill == null);
    if (g.cs.drill == null) break;
    final want = g.cs.moves[g.cs.ply];
    if (slip) {
      slip = false;
      play(g, moveNamed(g.pos, g.cs.side == RED ? 'Tướng 5 tiến 1' : 'Tướng 5 tiến 1'));
      expect(g.cs.drill!.errs, 1);
      expect(g.coach!.title, startsWith('✗'));
    }
    play(g, want);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const day = 86400000;
  late GameController g;
  setUp(() async {
    EngineService.remoteUrl = null;
    SharedPreferences.setMockInitialValues({});
    g = GameController(Store(await SharedPreferences.getInstance()));
    await g.init();
    await waitFor(() => g.pro != null);
  });
  tearDown(() => g.dispose());

  test('giáo trình: mọi biến hợp lệ, mã không trùng', () async {
    await g.setMode(Mode.course);
    final ids = <String>{};
    for (final ch in g.cs.data!.chapters) {
      for (final l in ch.lines) {
        expect(ids.add(l.id), isTrue);
        final p = Pos.start();
        for (final m in l.moves) {
          expect(p.isLegal(m), isTrue, reason: l.id);
          p.make(m);
        }
      }
    }
    expect(ids.length, 450);
  });

  test('luyện biến và lịch ôn', () async {
    var now = 1800000000000;
    g.clock = () => now;
    await g.setMode(Mode.course);
    final id = g.cs.line!.id;
    // rút ngắn biến để test nhanh (máy đáp mất 0,55 giây mỗi nước)
    void shorten() => g.cs.moves = g.cs.moves.sublist(0, 4);
    shorten();
    expect(g.csStatus(id), LineStatus.fresh);
    g.csStart();
    await runDrill(g);
    expect(g.coach!.csDone, isTrue);
    var c = g.cs.cards['$id:r']!;
    expect(c['iv'], 1);
    expect(c['due'], now + day);
    expect(g.csStatus(id), LineStatus.learn);

    // luyện trước hạn: không đẩy lịch
    now += 1000;
    g.csStart();
    await runDrill(g);
    expect(c['iv'], 1);
    expect(g.csDue, isEmpty);

    // đến hạn, đúng lần hai: đã thuộc
    now += day;
    expect(g.csDue.single.id, id);
    g.csStart();
    await runDrill(g);
    expect(c['iv'], 3);
    expect(g.csStatus(id), LineStatus.known);

    // luyện từ giữa biến: không tính vào lịch
    final reps = c['reps'];
    g.csStart(2);
    await runDrill(g);
    expect(c['reps'], reps);

    // sai một nước: phải ôn lại ngay
    g.csStart();
    await runDrill(g, slip: true);
    expect(c['iv'], 0);
    expect(g.csIsDue(id, RED), isTrue);

    // tiến độ còn sau khi mở lại
    final g2 = GameController(g.store)..clock = g.clock;
    expect(g2.cs.cards['$id:r']!['iv'], 0);
    g2.dispose();
  });

  test('luyện bên Đen: máy đi trước, gợi ý làm mất lượt hoàn hảo', () async {
    await g.setMode(Mode.course);
    g.csSetSide(BLACK);
    expect(g.flipped, isTrue);
    g.cs.moves = g.cs.moves.sublist(0, 2);
    g.csStart();
    await waitFor(() => g.state == 'user');
    expect(g.cs.ply, 1);
    g.csHint();
    expect(g.coach!.title, contains(g.pos.moveName(g.cs.moves[1])));
    await runDrill(g);
    expect(g.cs.cards['${g.cs.line!.id}:b']!['iv'], 0);
    g.csSetNote('x', ' ');
    g.csSetNote(g.cs.line!.id, 'nhớ nước này');
    expect(g.cs.notes, {g.cs.line!.id: 'nhớ nước này'});
  });

  test('đổi tab giữa lúc đang luyện không làm hỏng ván', () async {
    await g.setMode(Mode.course);
    g.csStart();
    play(g, g.cs.moves[0]);
    expect(g.state, 'ai');
    await g.setMode(Mode.play);
    await Future.delayed(const Duration(milliseconds: 700));
    expect(g.pos.toFen(), START_FEN);
    expect(g.state, 'user');
  });

  test('tua, tự phát, xoay bàn', () async {
    await g.setMode(Mode.course);
    final n = g.navLen;
    g.navGo(n);
    expect(g.cs.ply, n);
    g.navGo(0);
    expect(g.pos.toFen(), START_FEN);
    g.autoPlay();
    expect(g.autoPlaying, isTrue);
    await waitFor(() => g.cs.ply == 1);
    g.navGo(3); // tự tua thì thôi phát
    expect(g.autoPlaying, isFalse);
    await Future.delayed(const Duration(milliseconds: 1500));
    expect(g.cs.ply, 3);
    expect(g.flipped, isFalse);
    g.flipBoard();
    expect(g.flipped, isTrue);
    await g.openAnalysisHere();
    expect(g.mode, Mode.analysis);
    expect(g.flipped, isTrue);
    expect((g.an.ply, g.an.line.length), (3, n));
  });

  test('phân tích: phương án, nhánh, xoá, lưu', () async {
    g.an.ms = 500;
    await g.setMode(Mode.analysis);
    await waitFor(() => g.an.res != null);
    expect(g.an.res!.multi.length, 3);
    expect(g.arrows.length, 3);
    expect(g.anPvNames(g.an.res!.multi.first), isNotEmpty);
    play(g, moveNamed(g.pos, 'Pháo 2 bình 5'));
    play(g, moveNamed(g.pos, 'Mã 8 tiến 7')); // đi cả bên Đen
    expect(g.an.ply, 2);
    g.navGo(1);
    play(g, moveNamed(g.pos, 'Pháo 8 bình 5'));
    g.navGo(1);
    expect(g.an.at.kids.length, 2);
    expect(g.fullLine!.moves.map((x) => x.$2), [false, true]);
    g.anBranch(0);
    expect(g.hist.last.name, 'Mã 8 tiến 7');
    final g2 = GameController(g.store);
    await g2.setMode(Mode.analysis);
    expect(g2.pos.toFen(), g.pos.toFen());
    expect(g2.an.root!.kids.first.kids.length, 2);
    g2.dispose();
    g.anCut();
    expect(g.an.at.kids.single.m, g.an.line[1].m);
    expect(g.fullLine!.moves.last.$1, 'Pháo 8 bình 5');
    // xuất rồi nhập lại ra đúng thế
    g.navGo(2);
    final fen = g.pos.toFen(), text = g.anExport();
    g.anNew();
    expect(g.anImport(text).ok, isTrue);
    expect(g.pos.toFen(), fen);
    expect(g.anImport('linh tinh').ok, isFalse);
    expect(g.pos.toFen(), fen);
  });

  test('xếp thế cờ, rồi đánh tiếp với máy', () async {
    g.an.ms = 500;
    await g.setMode(Mode.analysis);
    g.setupBegin();
    g.setupEmpty();
    expect(g.an.setup!.err, isNull); // hai Tướng lệch cột: hợp lệ
    g.setupTool(R);
    g.tapSquare(4 * 9);
    g.setupTool(R); // bỏ cầm quân
    expect(g.an.setup!.tool, isNull);
    g.tapSquare(4 * 9); // dời quân
    g.tapSquare(5 * 9);
    expect(g.shownPos.b[4 * 9], 0);
    expect(g.shownPos.b[5 * 9], R);
    g.setupTool(-K); // Tướng thứ hai thay Tướng cũ
    g.tapSquare(4);
    expect(g.shownPos.b.where((x) => x == -K).length, 1);
    expect(g.an.setup!.err, isNotNull); // hai Tướng đối mặt
    g.setupDone();
    expect(g.an.setup, isNotNull, reason: 'thế sai không được nhận');
    g.tapSquare(3);
    expect(g.an.setup!.err, isNull);
    g.setupSide();
    g.setupDone();
    expect(g.an.setup, isNull);
    expect(g.pos.side, BLACK);
    final fen = g.pos.toFen();
    play(g, g.pos.legalMoves().first);
    expect(g.fullLine!.blackFirst, isTrue);
    expect(checkSetup(fen), isNull);
    final x = g.anExport();
    expect(g.anImport(x).ok, isTrue);
    expect(g.an.fen, fen);
    g.navGo(0);
    await g.anPlay();
    expect(g.mode, Mode.play);
    expect((g.pos.toFen(), g.userSide), (fen, BLACK));
  });

  test('sao lưu và khôi phục', () async {
    await g.setMode(Mode.course);
    final id = g.cs.line!.id;
    g.cs.moves = g.cs.moves.sublist(0, 1);
    g.csStart();
    await runDrill(g);
    g.csSetNote(id, 'ghi chú');
    await g.setMode(Mode.analysis);
    play(g, moveNamed(g.pos, 'Pháo 2 bình 5'));
    final fen = g.pos.toFen(), text = g.backupJson();
    expect(text.contains('olToken'), isFalse);
    final out = Platform.environment['BK_OUT'];
    if (out != null) File(out).writeAsStringSync(text);

    SharedPreferences.setMockInitialValues({});
    final g2 = GameController(Store(await SharedPreferences.getInstance()));
    await g2.init();
    final b = g2.readBackup(text)!;
    expect(b.bad, isEmpty);
    expect(b.count('course'), 1);
    await g2.applyBackup(b);
    expect(g2.mode, Mode.analysis);
    expect(g2.pos.toFen(), fen);
    expect(g2.cs.notes[id], 'ghi chú');
    g2.dispose();

    expect(g.readBackup('{}'), isNull);
    expect(g.readBackup('không phải json'), isNull);
    final d = jsonDecode(text) as Map<String, dynamic>;
    (d['data'] as Map)
      ..['level'] = 99
      ..['course'] = {'a:r': 'hỏng'}
      ..['olToken'] = 'bí mật';
    expect(g.readBackup(jsonEncode(d))!.bad.toSet(), {'level', 'course', 'olToken'});
  });

  final webFile = Platform.environment['BK_IN'];
  test('nhận file sao lưu do bản web tạo', skip: webFile == null, () async {
    final b = g.readBackup(File(webFile!).readAsStringSync())!;
    expect(b.bad, isEmpty);
    expect(b.good.keys, containsAll(['course', 'courseNote', 'analysis', 'opt']));
    await g.applyBackup(b);
    expect(g.cs.cards, isNotEmpty);
  });
}
