// Bàn cờ của caro, cờ úp, cờ vây.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/board.dart' show PieceWidget, XqGridPainter;
import '../ui/theme.dart';
import 'caro/caro.dart';
import 'caro/engine.dart' show caroN;
import 'lite.dart';
import 'up/engine.dart' show mvFrom, mvTo;
import 'up/up.dart';
import 'vay/vay.dart';

const kCaroX = Color(0xFFB3261E), kCaroO = Color(0xFF1F5A96);
const kPaper = Color(0xFFFBF6E9);

BoxDecoration _frame(double r, {Color? color, Gradient? gradient}) => BoxDecoration(
  borderRadius: BorderRadius.circular(r),
  color: color,
  gradient: gradient,
  boxShadow: const [
    BoxShadow(color: Color(0x143C230A), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x143C230A), blurRadius: 20, offset: Offset(0, 6)),
  ],
);

/// Bàn vuông n×n ô, chạm để đánh. Ô nhỏ thì chạm lần đầu chỉ ngắm, chạm lần nữa vào đúng chỗ đó mới đánh.
class TapGrid extends StatefulWidget {
  final LiteGame g;
  final int n;
  final double pad; // lề, tính theo số ô
  final bool Function(int) can;
  final void Function(int)? onOther; // chạm vào ô không đánh được
  final Decoration decoration;
  final CustomPainter Function(int aim) painter;
  const TapGrid({super.key, required this.g, required this.n, required this.pad, required this.can, this.onOther, required this.decoration, required this.painter});

  @override
  State<TapGrid> createState() => _TapGridState();
}

class _TapGridState extends State<TapGrid> {
  int _aim = -1, _at = -1;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: LayoutBuilder(
      builder: (context, box) {
        final cell = box.maxWidth / (widget.n + 2 * widget.pad), g = widget.g;
        if (_at != g.moves.length) {
          _aim = -1; // đã đi nước khác
          _at = g.moves.length;
        }
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final c = (d.localPosition.dx / cell - widget.pad).floor(), r = (d.localPosition.dy / cell - widget.pad).floor();
            if (c < 0 || r < 0 || c >= widget.n || r >= widget.n) return;
            final s = r * widget.n + c;
            if (!widget.can(s)) {
              widget.onOther?.call(s);
              return;
            }
            if ((g.twoTap ?? cell < 30) && _aim != s) {
              if (g.sound) g.onFx?.call('select');
              setState(() => _aim = s);
              return;
            }
            _aim = -1;
            g.play(s);
          },
          child: Container(
            decoration: widget.decoration,
            child: RepaintBoundary(child: CustomPaint(painter: widget.painter(_aim))),
          ),
        );
      },
    ),
  );
}

void _label(Canvas canvas, String t, Offset c, double size, Color color, {FontWeight w = FontWeight.w600}) {
  final tp = TextPainter(
    text: TextSpan(
      text: t,
      style: TextStyle(fontFamily: kFont, fontSize: size, fontWeight: w, color: color, height: 1),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
}

// ---------- Caro ----------
class CaroBoardView extends StatelessWidget {
  final CaroGame g;
  const CaroBoardView({super.key, required this.g});
  @override
  Widget build(BuildContext context) => TapGrid(
    g: g,
    n: caroN,
    pad: 0.25,
    can: g.can,
    decoration: _frame(10, color: kPaper),
    painter: (aim) => _CaroPainter([...g.board.b], g.moves.isEmpty ? -1 : g.moves.last, g.line, g.hint ?? -1, aim, g.turn),
  );
}

class _CaroPainter extends CustomPainter {
  final List<int> b, line;
  final int last, hint, aim, turn;
  const _CaroPainter(this.b, this.last, this.line, this.hint, this.aim, this.turn);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / (caroN * 100 + 50));
    canvas.translate(25, 25);
    const w = caroN * 100.0;
    Rect cell(int s) => Rect.fromLTWH(s % caroN * 100.0, s ~/ caroN * 100.0, 100, 100);
    if (last >= 0) canvas.drawRect(cell(last), Paint()..color = const Color(0x55E8C24A));
    for (final s in line) {
      canvas.drawRect(cell(s), Paint()..color = const Color(0x661F8A4C));
    }
    final pen = Paint()
      ..color = const Color(0xFFA9BFD0)
      ..strokeWidth = 3;
    for (var i = 0; i <= caroN; i++) {
      canvas.drawLine(Offset(i * 100, 0), Offset(i * 100, w), pen);
      canvas.drawLine(Offset(0, i * 100), Offset(w, i * 100), pen);
    }
    if (hint >= 0) {
      canvas.drawCircle(
        cell(hint).center,
        40,
        Paint()
          ..color = kArrowBest
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9,
      );
    }
    void mark(int s, int v, double alpha) {
      final c = cell(s).center;
      final p = Paint()
        ..color = (v > 0 ? kCaroX : kCaroO).withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 15;
      if (v > 0) {
        canvas.drawLine(c + const Offset(-26, -26), c + const Offset(26, 26), p);
        canvas.drawLine(c + const Offset(26, -26), c + const Offset(-26, 26), p);
      } else {
        canvas.drawCircle(c, 28, p);
      }
    }

    for (var s = 0; s < b.length; s++) {
      if (b[s] != 0) mark(s, b[s], 1);
    }
    if (aim >= 0) {
      canvas.drawRect(cell(aim).inflate(4), Paint()..color = const Color(0x331F8A4C));
      mark(aim, turn, 0.55);
    }
  }

  @override
  bool shouldRepaint(_CaroPainter old) => true;
}

// ---------- Cờ vây ----------
class VayBoardView extends StatelessWidget {
  final VayGame g;
  const VayBoardView({super.key, required this.g});
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return TapGrid(
      g: g,
      n: g.n,
      pad: 0.7,
      can: g.can,
      onOther: (s) {
        if (g.waiting) return g.toggleDead(s);
        if (!g.myTurn) return;
        final why = g.why(s);
        if (why == null) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(why), duration: const Duration(seconds: 2)));
      },
      decoration: _frame(8, gradient: LinearGradient(begin: const Alignment(-0.6, -1), end: const Alignment(0.6, 1), colors: [pal.wood1, pal.wood2])),
      painter: (aim) => _VayPainter(g, aim, pal.grid),
    );
  }
}

class _VayPainter extends CustomPainter {
  final VayGame g;
  final int aim;
  final Color grid;
  const _VayPainter(this.g, this.aim, this.grid);

  @override
  void paint(Canvas canvas, Size size) {
    final n = g.n;
    canvas.scale(size.width / (n * 100 + 140));
    canvas.translate(120, 120); // tâm ô (0,0)
    Offset at(int s) => Offset(s % n * 100.0, s ~/ n * 100.0);
    final end = (n - 1) * 100.0;
    final pen = Paint()
      ..color = grid
      ..strokeWidth = n > 13 ? 4 : 3;
    for (var i = 0; i < n; i++) {
      canvas.drawLine(Offset(i * 100, 0), Offset(i * 100, end), pen);
      canvas.drawLine(Offset(0, i * 100), Offset(end, i * 100), pen);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, end, end),
      Paint()
        ..color = grid
        ..style = PaintingStyle.stroke
        ..strokeWidth = n > 13 ? 9 : 6,
    );
    final a = n == 9 ? 2 : 3, h = n ~/ 2;
    for (final r in {a, h, n - 1 - a}) {
      for (final c in {a, h, n - 1 - a}) {
        if (n == 9 && (r == h) != (c == h)) continue;
        canvas.drawCircle(Offset(c * 100, r * 100), 12, Paint()..color = grid);
      }
    }
    final fs = n > 13 ? 44.0 : (n > 9 ? 36.0 : 28.0), lc = grid.withValues(alpha: 0.75);
    for (var i = 0; i < n; i++) {
      _label(canvas, 'ABCDEFGHJKLMNOPQRST'[i], Offset(i * 100, -88), fs, lc);
      _label(canvas, '${n - i}', Offset(-88, i * 100), fs, lc);
    }

    void stone(Offset o, int c, double alpha) {
      if (alpha == 1) canvas.drawCircle(o + const Offset(2, 5), 47, Paint()..color = const Color(0x55281400));
      canvas.drawCircle(
        o,
        47,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.4),
            radius: 0.9,
            colors: (c == 1 ? const [Color(0xFF6A6560), Color(0xFF1C1917)] : const [Color(0xFFFFFFFF), Color(0xFFD9D2C4)])
                .map((x) => x.withValues(alpha: alpha))
                .toList(),
          ).createShader(Rect.fromCircle(center: o, radius: 47)),
      );
    }

    final b = g.board;
    for (var s = 0; s < n * n; s++) {
      final c = b.col[b.pt(s)];
      if (c != 0) stone(at(s), c, g.dead.contains(s) ? 0.35 : 1);
    }
    if (g.last >= 0) {
      canvas.drawCircle(
        at(g.last),
        22,
        Paint()
          ..color = b.col[b.pt(g.last)] == 1 ? Colors.white : const Color(0xFF1C1917)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7,
      );
    }
    // đất: ô vuông nhỏ màu của bên chủ
    void land(int s, bool black, double k) {
      final r = Rect.fromCenter(center: at(s), width: 44 * k, height: 44 * k);
      canvas.drawRect(r, Paint()..color = black ? const Color(0xFF1C1917) : Colors.white);
      canvas.drawRect(
        r,
        Paint()
          ..color = const Color(0x99806040)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    if (g.scoring && !g.resigned) {
      for (var s = 0; s < n * n; s++) {
        final o = g.score.owner[s], c = b.col[b.pt(s)];
        if (o != 0 && (c == 0 || g.dead.contains(s))) land(s, o == 1, 1);
      }
    } else if (g.view case final v?) {
      for (var s = 0; s < n * n; s++) {
        final c = b.col[b.pt(s)], x = v[s];
        if (x.abs() < 0.25 || c == 1 && x > 0 || c == 2 && x < 0) continue;
        land(s, x > 0, x.abs());
      }
    }
    if (g.hint case final x? when x >= 0) {
      canvas.drawCircle(
        at(x),
        40,
        Paint()
          ..color = kArrowBest
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11,
      );
    }
    if (aim >= 0) {
      final p = Paint()
        ..color = const Color(0xCC1F8A4C)
        ..strokeWidth = 6;
      final o = at(aim);
      canvas.drawLine(Offset(o.dx, 0), Offset(o.dx, end), p);
      canvas.drawLine(Offset(0, o.dy), Offset(end, o.dy), p);
      stone(o, b.turn, 0.75);
    }
  }

  @override
  bool shouldRepaint(_VayPainter old) => true;
}

// ---------- Cờ úp ----------
class UpBoardView extends StatelessWidget {
  final UpGame g;
  const UpBoardView({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal, flip = g.vsAi && g.mySide < 0;
    return AspectRatio(
      aspectRatio: 900 / 1100,
      child: LayoutBuilder(
        builder: (context, box) {
          final k = box.maxWidth / 900, size = 100 * k, b = g.board;
          Offset at(int s) {
            final r = flip ? 9 - s ~/ 9 : s ~/ 9, c = flip ? 8 - s % 9 : s % 9;
            return Offset(50.0 + c * 100, 100.0 + r * 100);
          }

          final last = g.moves.isEmpty ? null : g.moves.last;
          final chk = g.inCheck ? b.king(b.side) : -1;
          final pieces = <(int, Widget)>[];
          for (var s = 0; s < 90; s++) {
            if (b.b[s] == 0) continue;
            final o = at(s) * k, id = g.ids[s], moved = last != null && mvTo(last) == s;
            pieces.add((
              moved || s == g.selected ? 1000 : id,
              AnimatedPositioned(
                key: ValueKey('quan-$id'),
                duration: Duration(milliseconds: moved ? 260 : 0),
                curve: Curves.easeInOutCubic,
                left: o.dx - size / 2,
                top: o.dy - size / 2,
                width: size,
                height: size,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: const Interval(0.5, 1, curve: Curves.easeOut),
                  switchOutCurve: const Interval(0.5, 1),
                  transitionBuilder: (c, a) => AnimatedBuilder(
                    animation: a,
                    child: c,
                    builder: (_, c) => Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(a.value, 1, 1), child: c),
                  ),
                  child: b.hid[s] == 1
                      ? FaceDown(key: const ValueKey('up'), red: b.b[s] > 0, size: size, selected: s == g.selected)
                      : PieceWidget(
                          key: ValueKey('ngua-${b.b[s]}'),
                          piece: b.b[s],
                          size: size,
                          hanChars: g.han,
                          selected: s == g.selected,
                          check: s == chk,
                        ),
                ),
              ),
            ));
          }
          pieces.sort((a, b) => a.$1.compareTo(b.$1));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              var c = ((d.localPosition.dx / k - 50) / 100).round(), r = ((d.localPosition.dy / k - 100) / 100).round();
              if (c < 0 || r < 0 || c > 8 || r > 9) return g.tap(-1);
              if (flip) {
                r = 9 - r;
                c = 8 - c;
              }
              g.tap(r * 9 + c);
            },
            child: Container(
              decoration: _frame(12 * k + 2, gradient: LinearGradient(begin: const Alignment(-0.6, -1), end: const Alignment(0.6, 1), colors: [pal.wood1, pal.wood2])),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12 * k + 2),
                      child: RepaintBoundary(child: CustomPaint(painter: XqGridPainter(pal.grid, flipped: flip))),
                    ),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _UpMarks([
                        if (last != null) ...[at(mvFrom(last)), at(mvTo(last))],
                      ], const [], const [], null),
                    ),
                  ),
                  for (final p in pieces) p.$2,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _UpMarks(
                          const [],
                          [for (final t in g.dests) if (b.b[t] == 0) at(t)],
                          [for (final t in g.dests) if (b.b[t] != 0) at(t)],
                          g.hint == null ? null : (at(mvFrom(g.hint!)), at(mvTo(g.hint!))),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Mặt sau của quân úp, viền theo màu bên
class FaceDown extends StatelessWidget {
  final bool red, selected;
  final double size;
  const FaceDown({super.key, required this.red, required this.size, this.selected = false});
  @override
  Widget build(BuildContext context) {
    final d = size * 0.88, color = red ? kRed : kBlack;
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Container(
          width: d,
          height: d,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: const Alignment(-0.3, -0.4),
              radius: 0.9,
              colors: red ? const [Color(0xFFD8695C), Color(0xFFA3311F)] : const [Color(0xFF6B625B), Color(0xFF2E2824)],
            ),
            border: Border.all(color: kPieceEdge, width: d * 0.05),
            boxShadow: [
              BoxShadow(color: const Color(0x59281400), offset: Offset(0, d * 0.06), blurRadius: d * 0.1),
              if (selected) BoxShadow(color: const Color(0xBF1F8A4C), spreadRadius: d * 0.07),
            ],
          ),
          child: Container(
            width: d * 0.62,
            height: d * 0.62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0x99FBF1DC), width: math.max(1, d * 0.03)),
              color: color.withValues(alpha: 0.25),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpMarks extends CustomPainter {
  final List<Offset> last, dots, rings;
  final (Offset, Offset)? arrow;
  const _UpMarks(this.last, this.dots, this.rings, this.arrow);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 900);
    for (final o in last) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: 94, height: 94), const Radius.circular(12)),
        Paint()..color = const Color(0x40286EC8),
      );
    }
    for (final o in dots) {
      canvas.drawCircle(o, 13, Paint()..color = const Color(0xBF1F8A4C));
    }
    final ring = Paint()
      ..color = const Color(0xD91F8A4C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    for (final o in rings) {
      canvas.drawCircle(o, 46, ring);
    }
    if (arrow case (final a, final b)) {
      final u = (b - a) / (b - a).distance, e = b - u * 26, s = e - u * 32, nrm = Offset(-u.dy, u.dx) * 23;
      final p = Paint()
        ..color = kArrowBest.withValues(alpha: 0.85)
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a + u * 30, s, p);
      canvas.drawPath(Path()..addPolygon([e, s + nrm, s - nrm], true), p);
    }
  }

  @override
  bool shouldRepaint(_UpMarks old) => true;
}
