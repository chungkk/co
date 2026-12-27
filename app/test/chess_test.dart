// So khớp luật và máy tìm nước cờ vua với bản JS (test/chess_ref.json sinh từ site/js/vua-engine.js).
import 'dart:convert';
import 'dart:io';

import 'package:co_tuong/engine/chess.dart';
import 'package:co_tuong/engine/engine.dart';
import 'package:flutter_test/flutter_test.dart';

int perft(Pos p, int d) {
  if (d == 0) return 1;
  var n = 0;
  for (final m in p.legalMoves()) {
    p.make(m);
    n += perft(p, d - 1);
    p.unmake();
  }
  return n;
}

void main() {
  setUpAll(() => rules = const ChessRules());
  final ref = jsonDecode(File('test/chess_ref.json').readAsStringSync()) as List;
  for (final r in ref) {
    final fen = r['fen'] as String;
    test('khớp bản JS: $fen', () {
      final p = Pos.fromFen(fen) as ChessPos, lm = p.legalMoves();
      expect(p.key, r['key'], reason: 'hash');
      expect(p.toFen(), r['out']);
      expect(p.evalSide(), r['eval']);
      expect(lm, r['moves']);
      expect([for (final m in lm) p.san(m, vn: true)], r['vn']);
      expect([for (final m in lm) p.san(m)], r['san']);
      expect(p.outcome()?.reason, (r['outcome'] as Map?)?['reason']);
      expect(p.outcome()?.winner, (r['outcome'] as Map?)?['winner']);
      expect(perft(p, 3), r['perft3']);
      expect(p.key, r['key'], reason: 'unmake phải trả lại nguyên thế cờ');
      final res = Search().run(p, const SearchOpts(depth: 4, timeMs: 1000000000, multipv: 3));
      expect([for (final x in res.multi) [x.move, x.score, x.pv.join(',')]], r['multi']);
      expect(res.nodes, r['nodes']);
      final q = Pos.fromFen(fen);
      for (final w in r['walk'] as List) {
        q.make(w[0] as int);
        expect([q.key, q.evalSide(), q.toFen()], (w as List).sublist(1));
      }
    });
  }

  test('perft chuẩn', () {
    for (final (fen, d, n) in const [
      (CHESS_START, 4, 197281),
      ('r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq -', 3, 97862),
      ('8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - -', 4, 43238),
      ('rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ -', 3, 62379),
    ]) {
      expect(perft(Pos.fromFen(fen), d), n, reason: fen);
    }
  });
}
