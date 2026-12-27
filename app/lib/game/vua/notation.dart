// Cờ vua: đọc FEN, PGN và biên bản người dùng dán vào (port từ site/js/vua-notation.js).
// Nhận ký hiệu quốc tế (Nf3, O-O, exd5, e8=Q), ký hiệu Việt (Mf3, V H X T M, 0-0), cờ hình (♘f3) và UCI (g1f3).
// Chú thích {…}, biến phụ (…), dấu !?, thời gian, kết quả đều được bỏ qua.
import 'dart:math' as math;

import '../../engine/chess.dart';
import '../../engine/engine.dart';
import '../notation.dart';

final _fenRe = RegExp(
  r'(?:[rnbqkpRNBQKP1-8]{1,8}/){7}[rnbqkpRNBQKP1-8]{1,8}(?:\s+[wb](?:\s+(?:-|[KQkq]{1,4})(?:\s+(?:-|[a-h][36]))?)?(?:\s+\d+\s+\d+)?)?',
);

String? chessCheckFen(String fen) {
  final f = fen.trim().split(RegExp(r'\s+')), rows = f[0].split('/'), s = f.length > 1 ? f[1] : 'w';
  if (rows.length != 8) return 'FEN phải có 8 hàng.';
  var w = 0, b = 0;
  for (var i = 0; i < 8; i++) {
    var n = 0;
    for (final ch in rows[i].split('')) {
      if (RegExp(r'[1-8]').hasMatch(ch)) {
        n += int.parse(ch);
      } else if (RegExp(r'[kqrbnpKQRBNP]').hasMatch(ch)) {
        n++;
      } else {
        return 'FEN có ký tự lạ: $ch';
      }
      if (ch == 'K') w++;
      if (ch == 'k') b++;
      if ((i == 0 || i == 7) && ch.toLowerCase() == 'p') return 'Tốt không thể đứng ở hàng 1 hoặc hàng 8.';
    }
    if (n != 8) return 'Mỗi hàng của FEN phải có đúng 8 ô.';
  }
  if (w != 1 || b != 1) return 'Thế cờ phải có đúng một Vua mỗi bên.';
  if (s != 'w' && s != 'b') return 'FEN thiếu bên tới lượt (w hoặc b).';
  final p = ChessPos.fromFen(fen);
  if (p.inCheck(-p.side)) return 'Bên vừa đi đang bị chiếu: thế cờ không hợp lệ.';
  return null;
}

/// Thế cờ tự xếp: thêm số lượng quân (mỗi quân phong cấp mất một Tốt), để máy chủ engine không gặp thế cờ vô lý
String? chessCheckSetup(String fen) {
  final err = chessCheckFen(fen);
  if (err != null) return err;
  final bd = fen.trim().split(RegExp(r'\s+'))[0];
  for (final (name, up) in const [('Trắng', true), ('Đen', false)]) {
    int n(String c) => (up ? c.toUpperCase() : c).allMatches(bd).length;
    if (n('p') > 8) return '$name có quá 8 Tốt.';
    final extra = math.max(0, n('q') - 1) + math.max(0, n('r') - 2) + math.max(0, n('b') - 2) + math.max(0, n('n') - 2);
    if (extra > 8 - n('p')) return '$name có quá nhiều quân: mỗi quân phong cấp phải mất một Tốt.';
  }
  return null;
}

/// Bỏ chú thích và biến phụ lồng nhau
String _strip(String t) {
  t = t.replaceAll(RegExp(r'\{[^}]*\}'), ' ').replaceAll(RegExp(r';[^\n]*'), ' ').replaceAll(RegExp(r'^%.*$', multiLine: true), ' ');
  final out = StringBuffer();
  var d = 0;
  for (final ch in t.split('')) {
    if (ch == '(') {
      d++;
    } else if (ch == ')') {
      d = math.max(0, d - 1);
    } else if (d == 0) {
      out.write(ch);
    }
  }
  return out.toString().replaceAll(RegExp(r'\$\d+'), ' ');
}

const _fig = {'♔': 'K', '♚': 'K', '♕': 'Q', '♛': 'Q', '♖': 'R', '♜': 'R', '♗': 'B', '♝': 'B', '♘': 'N', '♞': 'N', '♙': '', '♟': ''};
const _vn = {'V': 'K', 'H': 'Q', 'X': 'R', 'T': 'B', 'M': 'N', 'Đ': 'P'};
final _tok = RegExp(r'^(?:[KQRBN]?[a-h]?[1-8]?[x:-]?[a-h][1-8](?:=?[QRBN])?|O-O(?:-O)?|[a-h][1-8][a-h][1-8][qrbn]?)$');

List<String?> _tokens(String text, bool vn) {
  final out = <String?>[];
  final t = text.replaceAll(RegExp('[\uFE0E\uFE0F]'), '').replaceAllMapped(RegExp('[♔-♟]'), (m) => _fig[m[0]] ?? '');
  for (var w in t.split(RegExp(r'\s+'))) {
    w = w.replaceFirst(RegExp(r'^\d+\s*\.+'), '').replaceFirst(RegExp(r'^\.+'), '');
    if (w.isEmpty || RegExp(r'^\d+\.*$').hasMatch(w)) continue;
    if (RegExp(r'^(1-0|0-1|1/2-1/2|½-½|\*|e\.?p\.?)$', caseSensitive: false).hasMatch(w)) continue;
    w = w
        .replaceFirst(RegExp(r'[+#!?†‡]+$'), '')
        .replaceFirst(RegExp(r'^(0-0-0|[oO]-[oO]-[oO])$'), 'O-O-O')
        .replaceFirst(RegExp(r'^(0-0|[oO]-[oO])$'), 'O-O');
    if (vn) w = w.replaceAllMapped(RegExp('[VHXTMĐ]'), (m) => _vn[m[0]]!);
    if (_tok.hasMatch(w)) {
      out.add(w);
    } else if (out.isNotEmpty || RegExp(r'[a-h][1-8]').hasMatch(w)) {
      out.add(null);
    }
  }
  while (out.isNotEmpty && out.last == null) {
    out.removeLast();
  }
  return out;
}

String _bare(String s) => s.replaceAll(RegExp(r'[+#x:=-]'), '');
final _parts = RegExp(r'^([KQRBN]?)([a-h]?)([1-8]?)([a-h][1-8])([QRBN]?)$');

/// So một ký hiệu với các nước hợp lệ (bỏ qua dấu x, =, và phân biệt thừa/thiếu nếu chỉ còn một nước)
int? _find(ChessPos p, String w) {
  final u = p.fromUci(w);
  if (u != 0) return u;
  final legal = p.legalMoves(), keys = {for (final m in legal) m: p.san(m)};
  if (w[0] == 'O') return legal.where((m) => keys[m]!.replaceAll(RegExp(r'[+#]'), '') == w).firstOrNull;
  final exact = legal.where((m) => _bare(keys[m]!) == _bare(w)).firstOrNull;
  if (exact != null) return exact;
  final x = _parts.firstMatch(_bare(w));
  if (x == null) return null;
  final kind = x[1]!.isEmpty ? 6 : ' KQRBN'.indexOf(x[1]!);
  final c = [
    for (final m in legal)
      if (p.b[moveFrom(m)].abs() == kind &&
          sqName(moveTo(m)) == x[4] &&
          (x[2]!.isEmpty || sqName(moveFrom(m))[0] == x[2]) &&
          (x[3]!.isEmpty || sqName(moveFrom(m))[1] == x[3]) &&
          (m >> 14 != 0 ? m >> 14 == (x[5]!.isEmpty ? 2 : ' KQRBN'.indexOf(x[5]!)) : x[5]!.isEmpty))
        m,
  ];
  return c.length == 1 ? c.first : null;
}

({List<int> moves, int? bad}) _replay(ChessPos start, List<String?> toks) {
  final p = start.clone(), moves = <int>[];
  for (final w in toks) {
    final m = w == null ? null : _find(p, w);
    if (m == null) return (moves: moves, bad: moves.length);
    moves.add(m);
    p.make(m);
  }
  return (moves: moves, bad: null);
}

/// fen null = thế ban đầu. PGN nhiều ván: chỉ lấy ván đầu.
ImportResult chessParse(String text) {
  text = text.replaceAll('\r', '');
  String? fen;
  var rest = text;
  final fm = _fenRe.firstMatch(text);
  if (fm != null) {
    fen = fm[0]!.trim();
    if (!RegExp(r'\s[wb]').hasMatch(fen)) fen += ' w';
    final err = chessCheckFen(fen);
    if (err != null) return ImportResult(err: err);
    fen = ChessPos.fromFen(fen).toFen();
    if (fen == CHESS_START) fen = null;
    rest = '${text.substring(0, fm.start)} ${text.substring(fm.end)}';
  }
  // PGN: bỏ các dòng [Tên "…"]; sang ván thứ hai thì dừng
  final tag = RegExp(r'\[\w+\s+"');
  if (RegExp(r'^\s*\[\w+\s+"', multiLine: true).hasMatch(rest)) {
    final body = rest.split(RegExp(r'\n(?=\s*\[Event\s+")')).firstWhere(tag.hasMatch);
    rest = body.replaceAll(RegExp(r'^\s*\[\w+\s+"[^\n]*\]\s*$', multiLine: true), ' ');
  }
  rest = _strip(rest);
  final start = ChessPos.fromFen(fen ?? CHESS_START);
  ({String name, int n, List<int> moves, int? bad, double score})? best;
  for (final (name, vn) in const [('san', false), ('vn', true)]) {
    final toks = _tokens(rest, vn);
    if (toks.isEmpty) continue;
    final r = _replay(start, toks);
    final double score = r.moves.length - (r.bad != null ? 0.5 : 0.0);
    if (best == null || score > best.score) best = (name: name, n: toks.length, moves: r.moves, bad: r.bad, score: score);
  }
  if (best == null) {
    if (fm != null) return ImportResult(fen: fen);
    return const ImportResult(
      err:
          'Không đọc được thế cờ hay nước đi nào. Hãy dán FEN, PGN hoặc biên bản như "1. e4 e5 2. Nf3 Nc6…" '
          'hay "1. e4 e5 2. Mf3 Mc6…".',
    );
  }
  return ImportResult(
    fen: fen,
    moves: best.moves,
    notation: best.name,
    warn: best.bad != null
        ? 'Chỉ đọc được ${best.moves.length}/${best.n} nước: nước thứ ${best.bad! + 1} không hợp lệ ở thế cờ đó.'
        : null,
  );
}
