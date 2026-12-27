// Vẽ quân cờ vua và ô bàn cờ vua. Nét vẽ (SVG path) được đọc một lần rồi giữ lại.
import 'package:flutter/material.dart';

import '../game/analysis.dart' show absT;
import 'chess_shapes.dart';
import 'theme.dart';

const kSquareLight = Color(0xFFECD3A4), kSquareDark = Color(0xFFB07C4F);

/// Đọc các lệnh M L H V Q Z viết hoa (đủ cho chess_shapes.dart)
Path svgPath(String d) {
  final p = Path()..fillType = PathFillType.nonZero;
  var x = 0.0, y = 0.0, cmd = '';
  final toks = RegExp(r'[A-Z]|-?\d*\.?\d+').allMatches(d).map((m) => m[0]!).toList();
  var i = 0;
  double n() => double.parse(toks[i++]);
  while (i < toks.length) {
    final c = toks[i].codeUnitAt(0);
    if (c >= 65 && c <= 90) cmd = toks[i++];
    switch (cmd) {
      case 'M':
        p.moveTo(x = n(), y = n());
        cmd = 'L';
      case 'L':
        p.lineTo(x = n(), y = n());
      case 'H':
        p.lineTo(x = n(), y);
      case 'V':
        p.lineTo(x, y = n());
      case 'Q':
        final a = n(), b = n();
        p.quadraticBezierTo(a, b, x = n(), y = n());
      case 'Z':
        p.close();
      default:
        throw FormatException('Lệnh SVG lạ: $cmd');
    }
  }
  return p;
}

final _cache = <int, (Path, Path)>{};
(Path, Path) _shape(int p) => _cache.putIfAbsent(p, () {
  final (wb, wl, bb, bl) = chessShapes[absT(p)]!;
  return p > 0 ? (svgPath(wb), svgPath(wl)) : (svgPath(bb), svgPath(bl));
});

/// Vẽ quân [p] trong khung vuông [box]
void paintChessPiece(Canvas canvas, int p, Rect box) {
  final (body, line) = _shape(p);
  final white = p > 0;
  final ink = white ? const Color(0xFF2A201A) : const Color(0xFF241C17);
  canvas
    ..save()
    ..translate(box.left, box.top)
    ..scale(box.width / 100)
    ..drawPath(body.shift(const Offset(0, 2.5)), Paint()..color = const Color(0x40281400))
    ..drawPath(body, Paint()..color = white ? const Color(0xFFFFFDF6) : const Color(0xFFE9DCC4))
    ..drawPath(line, Paint()..color = ink)
    ..drawPath(
      line,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = white ? 1.2 : 0.8,
    )
    ..restore();
}

class ChessPiece extends StatelessWidget {
  final int piece;
  final double size;
  const ChessPiece({super.key, required this.piece, required this.size});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _PiecePainter(piece));
}

class _PiecePainter extends CustomPainter {
  final int p;
  const _PiecePainter(this.p);
  @override
  void paint(Canvas canvas, Size size) => paintChessPiece(canvas, p, Offset.zero & size);
  @override
  bool shouldRepaint(_PiecePainter old) => old.p != p;
}

/// Ô bàn cờ và tọa độ a–h, 1–8. Hệ tọa độ 800×800.
class ChessGridPainter extends CustomPainter {
  final bool flipped;
  const ChessGridPainter({required this.flipped});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 800);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 800, 800), Paint()..color = kSquareLight);
    final dark = Paint()..color = kSquareDark;
    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        if ((r + c).isOdd) canvas.drawRect(Rect.fromLTWH(c * 100, r * 100, 100, 100), dark);
      }
    }
    void text(String t, bool onDark, Offset Function(Size) at) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(
            fontFamily: kFont,
            fontSize: 21,
            fontWeight: FontWeight.w700,
            height: 1,
            color: onDark ? const Color(0xFFF3DFB8) : const Color(0xFF8F5F36),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at(tp.size));
    }

    for (var i = 0; i < 8; i++) {
      final k = flipped ? 7 - i : i;
      text('abcdefgh'[k], i.isEven, (s) => Offset(i * 100 + 94 - s.width, 794 - s.height));
      text('${8 - k}', i.isOdd, (s) => Offset(6, i * 100 + 6));
    }
  }

  @override
  bool shouldRepaint(ChessGridPainter old) => old.flipped != flipped;
}
