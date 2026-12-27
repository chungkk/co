// Cờ vua chạy trên khung chung: đấu máy, phong cấp, bài tập, ván hay, giáo trình, phân tích, nhập PGN, sao lưu.
import 'dart:convert';

import 'package:co_tuong/data/data.dart';
import 'package:co_tuong/engine/chess.dart';
import 'package:co_tuong/engine/engine.dart';
import 'package:co_tuong/engine/engine_service.dart';
import 'package:co_tuong/game/analysis.dart';
import 'package:co_tuong/game/controller.dart';
import 'package:co_tuong/game/game_def.dart';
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

int san(Pos p, String name) => p.legalMoves().firstWhere((m) => p.moveKey(m) == name, orElse: () => throw StateError('$name ở ${p.toFen()}'));
void play(GameController g, int m) {
  g.tapSquare(moveFrom(m));
  g.tapSquare(moveTo(m));
  if (g.promo.isNotEmpty) g.pickPromo(m);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameController g;
  setUp(() async {
    setGame(gameDefs[1]);
    EngineService.remoteUrl = null;
    SharedPreferences.setMockInitialValues({});
    g = GameController(Store(await SharedPreferences.getInstance()));
    await g.init();
    await waitFor(() => g.pro != null);
  });
  tearDown(() {
    g.dispose();
    setGame(gameDefs[0]);
  });

  test('đấu với máy: đi nước, thầy chấm, máy đáp, gợi ý, đi lại', () async {
    expect(g.state, 'user');
    expect(g.proMoves(g.pos)!.length, greaterThan(3)); // hash khớp sách
    play(g, san(g.pos, 'e4'));
    await waitFor(() => g.hist.length == 2 && g.state == 'user');
    expect(g.hist[0].cls, isIn(['best', 'book', 'good']));
    expect(g.coach!.opening, isNotNull);
    g.primaryAction();
    await waitFor(() => g.coach!.title == '💡 Gợi ý');
    g.secondaryAction();
    expect(g.pos.toFen(), CHESS_START);
    // khóa lưu riêng, không đụng cờ tướng
    expect(g.store.sp.getKeys().where((k) => k.startsWith('cotuong.')), isEmpty);
    expect(g.store.sp.getKeys(), contains('covua.game'));
  });

  test('phong cấp hỏi quân, nhập thành, hòa pat', () async {
    await g.setMode(Mode.analysis);
    g.an.on = false;
    expect(g.anImport('8/P5k1/8/8/8/8/8/4K2R w K - 0 1').ok, isTrue);
    g.tapSquare(8);
    g.tapSquare(0);
    expect(g.promo.length, 4);
    g.tapSquare(20); // chạm chỗ khác: bỏ
    expect(g.promo, isEmpty);
    expect(g.selected, -1);
    g.tapSquare(8);
    g.tapSquare(0);
    g.pickPromo(g.promo.firstWhere((m) => m >> 14 == N));
    expect(g.pos.b[0], N);
    expect(g.hist.last.name, 'a8=M');
    g.anNew();
    expect(g.anImport('4k3/8/8/8/8/8/8/4K2R w K - 0 1').ok, isTrue);
    play(g, san(g.pos, 'O-O'));
    expect(g.hist.last.name, '0-0');
    expect(g.coach!.lines.join(), contains('Nhập thành ngắn'));
    expect(g.anImport('7k/5Q2/8/6K1/8/8/8/8 w - - 0 1').ok, isTrue);
    play(g, san(g.pos, 'Kg6'));
    expect(g.coach!.title, 'Hòa');
    expect(endScore(g.pos), 0);
  });

  test('ván kết thúc hòa/thắng khi đấu máy', () async {
    await g.playFrom(fen: '7k/8/5KQ1/8/8/8/8/8 w - -', moves: const [], side: RED, lines: const []);
    await waitFor(() => g.state == 'user' && g.lastScore != 0);
    play(g, san(g.pos, 'Qg7#'));
    await waitFor(() => g.result != null);
    expect(g.result!.text, 'Bạn thắng! Chiếu bí.');
    await g.playFrom(fen: '7k/5Q2/8/6K1/8/8/8/8 w - -', moves: const [], side: RED, lines: const []);
    play(g, san(g.pos, 'Kg6'));
    await waitFor(() => g.result != null || g.state == 'confirm');
    expect(g.result!.winner, 0);
    expect(g.result!.text, contains('pat'));
    expect(g.hist.last.cls, isIn(['mistake', 'blunder']));
  });

  test('bài tập: chiếu bí và bài tìm nước thắng', () async {
    await g.setMode(Mode.puzzle);
    expect(g.pzCol!.id, 'chieu-bi-1');
    play(g, g.pzCur!.sol[0]);
    await waitFor(() => g.state == 'done');
    expect(g.coach!.title, contains('Chiếu bí!'));
    await g.openCollection('bat-doi');
    expect(g.pzCur!.win, isTrue);
    expect(g.userSide, g.pos.side);
    // nước khác lời giải là sai dù hợp lệ
    play(g, g.pos.legalMoves().firstWhere((m) => m != g.pzCur!.sol[0] && m >> 14 == 0));
    await waitFor(() => g.state == 'fail');
    g.retryPuzzle();
    for (var i = 0; i < g.pzCur!.sol.length; i += 2) {
      await waitFor(() => g.state == 'user');
      play(g, g.pzCur!.sol[i]);
    }
    await waitFor(() => g.state == 'done');
    expect(g.coach!.lines.first, contains('lần thử sai'));
    expect(g.solvedCount, 1);
  });

  test('mọi bài tập, ván hay, biến khai cuộc đều nạp được và hợp lệ', () async {
    var np = 0, ng = 0, nl = 0;
    for (final c in await loadPuzzleIndex()) {
      if (c.id == reviewColId) continue;
      for (final x in (await loadPuzzleCollection(c.id)).items) {
        final p = Pos.fromFen(x.fen);
        for (final m in x.sol) {
          expect(p.isLegal(m), isTrue, reason: '${c.id} ${x.fen}');
          p.make(m);
        }
        if (!x.win) expect(isMate(p), isTrue, reason: x.fen);
        if (x.theme != null) expect(game.themeName(x.theme!), isNot(x.theme), reason: x.theme);
        np++;
      }
    }
    for (final c in await loadGameIndex()) {
      for (final x in (await loadGameCollection(c.id)).games) {
        final p = x.fen != null ? Pos.fromFen(x.fen!) : Pos.start();
        for (final m in x.decodeMoves()) {
          expect(p.isLegal(m), isTrue, reason: c.id);
          p.make(m);
        }
        ng++;
      }
    }
    for (final ch in (await loadCourse()).chapters) {
      for (final l in ch.lines) {
        final p = Pos.start();
        for (final m in l.moves) {
          expect(p.isLegal(m), isTrue, reason: l.id);
          p.make(m);
        }
        nl++;
      }
    }
    expect((np, ng, nl), (1727, 1319, 386));
  });

  test('ván hay và giáo trình', () async {
    await g.setMode(Mode.games);
    g.gmGoto(5);
    expect(g.hist.length, 5);
    await g.setMode(Mode.course);
    g.csGoto(3);
    expect(g.fullLine!.moves.length, g.cs.moves.length);
    await g.openAnalysisHere();
    expect(g.mode, Mode.analysis);
    expect(g.an.ply, 3);
    // kỳ phổ xuất ra nhập lại được
    final r = parseImport(g.anExport());
    expect(r.err, isNull);
    expect(r.warn, isNull);
    expect(r.moves, g.an.line.map((n) => n.m));
  });

  test('nhập PGN, SAN, chữ Việt, UCI, lỗi', () {
    const want = ['e4', 'e5', 'Nf3', 'Nc6', 'Bb5', 'a6', 'O-O'];
    List<String> names(ImportResult r) {
      final p = r.fen != null ? Pos.fromFen(r.fen!) : Pos.start();
      return [
        for (final m in r.moves)
          () {
            final n = p.moveKey(m);
            p.make(m);
            return n;
          }(),
      ];
    }

    for (final t in [
      '[Event "A"]\n[Result "1-0"]\n\n1. e4 {hay} e5 2. Nf3 (2. f4 exf4 (2... d5)) Nc6 3. Bb5! a6 4. O-O 1-0\n\n[Event "B"]\n\n1. d4 d5',
      '1.e4 e5 2.Nf3 Nc6 3.Bb5 a6 4.0-0',
      '1. e4 e5 2. Mf3 Mc6 3. Tb5 a6 4. 0-0',
      'e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 e1g1',
      '1. e4 e5 2. ♘f3 ♞c6 3. ♗b5 a6 4. O-O',
    ]) {
      final r = parseImport(t);
      expect(r.err, isNull, reason: t);
      expect(r.warn, isNull, reason: t);
      expect(names(r), want, reason: t);
    }
    expect(parseImport('xin chào').err, isNotNull);
    expect(parseImport('8/8/8/8/8/8/8/4K3 w - - 0 1').err, contains('Vua'));
    expect(parseImport('1. e4 e5 2. Ke3').warn, contains('nước thứ 3'));
    expect(checkSetup('4k3/8/8/8/8/8/PPPPPPPP/QQ2K3 w - -'), contains('phong cấp'));
  });

  test('đổi ký hiệu quốc tế dựng lại tên nước', () async {
    play(g, san(g.pos, 'Nf3'));
    await waitFor(() => g.hist.length == 2 && g.state == 'user');
    expect(g.hist[0].name, 'Mf3');
    g.setOptions(look: true);
    await waitFor(() => g.hist.isNotEmpty && g.hist[0].name == 'Nf3');
    expect(jsonDecode(g.store.sp.getString('covua.opt')!)['intl'], isTrue);
    g.setOptions(look: false);
  });

  test('sao lưu riêng từng môn', () async {
    final b = g.backupJson();
    expect(jsonDecode(b)['app'], 'covua');
    expect(g.readBackup(b), isNotNull);
    expect(g.readBackup(b.replaceFirst('covua', 'cotuong')), isNull);
  });

  test('kết quả Stockfish: phong cấp, nhập thành', () {
    final p = Pos.fromFen('8/P5k1/8/8/8/8/8/4K2R w K -');
    final r = fromRemote(p, {
      'multi': [
        {'pv': ['a7a8q', 'g7f7'], 'cp': 900},
        {'pv': ['e1g1'], 'cp': 500},
      ],
      'depth': 20,
    })!;
    expect(r.multi[0].score, 900);
    expect(p.moveKey(r.multi[1].move), 'O-O');
  });
}
