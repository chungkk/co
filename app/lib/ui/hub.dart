// Màn chọn môn cờ và phần chuyển giữa các môn.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/chess.dart' show N, Q, R;
import '../engine/engine.dart' show K;
import '../game/controller.dart';
import '../game/game_def.dart';
import '../lite/boards.dart' show kCaroO, kCaroX, kPaper;
import '../lite/caro/caro.dart';
import '../lite/lite.dart';
import '../lite/page.dart';
import '../lite/up/up.dart';
import '../lite/vay/vay.dart';
import 'chess_pieces.dart';
import 'home.dart';
import 'theme.dart';

class HubEntry {
  final String id, title, about;

  /// null = môn dùng khung đầy đủ ([gameDefs])
  final LiteGame Function(SharedPreferences sp)? lite;
  const HubEntry(this.id, this.title, this.about, [this.lite]);
}

final hubEntries = <HubEntry>[
  for (final d in gameDefs) HubEntry(d.id, d.title, d.about),
  HubEntry('up', 'Cờ Úp', 'Quân xáo úp, đi rồi mới biết quân gì', (sp) => UpGame(Store(sp, 'coup.'))),
  HubEntry('caro', 'Cờ Caro', 'Năm quân liền là thắng, có luật chặn hai đầu', (sp) => CaroGame(Store(sp, 'caro.'))),
  HubEntry('vay', 'Cờ Vây', 'Bàn 9×9, 13×13 và 19×19, tự tính điểm', (sp) => VayGame(Store(sp, 'covay.'))),
];

class CoApp extends StatefulWidget {
  final SharedPreferences sp;
  final void Function(String)? onFx;
  const CoApp({super.key, required this.sp, this.onFx});
  @override
  State<CoApp> createState() => CoAppState();
}

class CoAppState extends State<CoApp> {
  HubEntry? cur;
  GameController? full;
  LiteGame? lite;

  String? get last => widget.sp.getString('co.last');

  @override
  void initState() {
    super.initState();
    // --dart-define=START_GAME=vua|up|…|hub: mở thẳng một môn (dùng khi chụp màn hình)
    const forced = String.fromEnvironment('START_GAME');
    final id = forced.isNotEmpty ? forced : last;
    final e = hubEntries.where((x) => x.id == id).firstOrNull;
    if (e != null) _open(e);
  }

  void _open(HubEntry e) {
    cur = e;
    widget.sp.setString('co.last', e.id);
    if (e.lite != null) {
      setGame(gameDefs[0]); // cờ úp dùng quân và bàn của cờ tướng
      lite = e.lite!(widget.sp)
        ..onFx = widget.onFx
        ..init();
    } else {
      setGame(gameDefs.firstWhere((d) => d.id == e.id));
      full = GameController(Store(widget.sp))
        ..onFx = widget.onFx
        ..init();
    }
  }

  void open(HubEntry e) => setState(() => _open(e));

  /// Về màn chọn môn; ván đang chơi đã được lưu sau từng nước
  void toHub() {
    final f = full, l = lite;
    setState(() {
      cur = null;
      full = null;
      lite = null;
    });
    // trang cũ còn nghe controller tới hết khung hình này
    WidgetsBinding.instance.addPostFrameCallback((_) {
      f?.dispose();
      l?.dispose();
    });
  }

  @override
  void dispose() {
    full?.dispose();
    lite?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Cờ',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: switch (cur) {
      null => HubPage(last: last, onOpen: open),
      final e when lite != null => LitePage(key: ValueKey(e.id), g: lite!, title: e.title, onHub: toHub),
      final e => HomePage(key: ValueKey(e.id), g: full!, onHub: toHub),
    },
  );
}

class HubPage extends StatelessWidget {
  final String? last;
  final ValueChanged<HubEntry> onOpen;
  const HubPage({super.key, required this.last, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth, side = w >= 600 ? 32.0 : 16.0, inner = math.min(w - 2 * side, 1080.0);
            final cols = inner >= 860 ? 3 : (inner >= 520 ? 2 : 1);
            final cw = (inner - 16 * (cols - 1)) / cols;
            return ListView(
              padding: EdgeInsets.fromLTRB((w - inner) / 2, w >= 600 ? 40 : 20, (w - inner) / 2, 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                Text('Cờ', style: TextStyle(fontSize: w >= 600 ? 56 : 40, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -1)),
                const SizedBox(height: 4),
                Text('Chọn môn để chơi. Ván đang dở của mỗi môn được giữ riêng.', style: TextStyle(fontSize: 15, color: pal.muted)),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 16,
                  runSpacing: cols == 1 ? 12 : 16,
                  children: [
                    for (final e in hubEntries)
                      SizedBox(
                        width: cw,
                        child: _Card(e: e, tall: cols > 1, isLast: e.id == last, onTap: () => onOpen(e)),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final HubEntry e;
  final bool tall, isLast;
  final VoidCallback onTap;
  const _Card({required this.e, required this.tall, required this.isLast, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final art = CustomPaint(painter: HubArt(e.id, pal), size: Size.infinite);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(e.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(e.about, maxLines: tall ? 2 : 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.35, color: pal.muted)),
        if (isLast) ...[
          const SizedBox(height: 4),
          Text('Chơi gần nhất', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: pal.accent)),
        ],
      ],
    );
    return Semantics(
      button: true,
      child: Material(
        color: pal.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isLast ? pal.accent : pal.line, width: isLast ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('mon-${e.id}'),
          onTap: onTap,
          child: tall
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(aspectRatio: 16 / 9, child: ClipRect(child: art)),
                    // các thẻ cùng hàng cao bằng nhau, chữ to vẫn không tràn
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 106),
                      child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 14), child: text),
                    ),
                  ],
                )
              : Row(
                  children: [
                    SizedBox(width: 128, height: 104, child: ClipRect(child: art)),
                    Expanded(
                      child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 8, 8), child: text),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(Icons.chevron_right, color: pal.muted),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Một góc bàn cờ thật của từng môn. Vẽ theo ô 60×60, giữa tranh là gốc tọa độ.
class HubArt extends CustomPainter {
  final String id;
  final Palette pal;
  const HubArt(this.id, this.pal);

  @override
  void paint(Canvas canvas, Size size) {
    final wood = Paint()
      ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [pal.wood1, pal.wood2]).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, id == 'caro' ? (Paint()..color = kPaper) : wood);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(math.max(size.width / 320, size.height / 180));
    final pen = Paint()
      ..color = id == 'caro' ? const Color(0xFFA9BFD0) : pal.grid
      ..strokeWidth = 1.6;
    void lines(double off) {
      for (var i = -4; i <= 4; i++) {
        canvas.drawLine(Offset(i * 60 + off, -200), Offset(i * 60 + off, 200), pen);
        canvas.drawLine(Offset(-300, i * 60 + off), Offset(300, i * 60 + off), pen);
      }
    }

    void disc(Offset o, Color edge, List<Color> fill) {
      canvas.drawCircle(o + const Offset(0, 3), 26, Paint()..color = const Color(0x55281400));
      canvas.drawCircle(o, 26, Paint()..shader = RadialGradient(center: const Alignment(-0.3, -0.4), radius: 0.9, colors: fill).createShader(Rect.fromCircle(center: o, radius: 26)));
      canvas.drawCircle(
        o,
        26,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    void ring(Offset o, Color c, double r) => canvas.drawCircle(
      o,
      r,
      Paint()
        ..color = c
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    void xq(Offset o, String t, bool red) {
      final c = red ? kRed : kBlack;
      disc(o, kPieceEdge, const [Color(0xFFFFFAF0), Color(0xFFF1DFBA)]);
      ring(o, c.withValues(alpha: 0.55), 20.5);
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(fontFamily: kHanFont, fontSize: 26, fontWeight: FontWeight.w700, color: c, height: 1),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }

    void down(Offset o, bool red) {
      disc(o, kPieceEdge, red ? const [Color(0xFFD8695C), Color(0xFFA3311F)] : const [Color(0xFF6B625B), Color(0xFF2E2824)]);
      ring(o, const Color(0x99FBF1DC), 16);
    }

    switch (id) {
      case 'tuong':
        lines(0);
        canvas.drawLine(const Offset(-60, -60), const Offset(60, 60), pen);
        canvas.drawLine(const Offset(60, -60), const Offset(-60, 60), pen);
        xq(Offset.zero, '帥', true);
        xq(const Offset(-60, -60), '馬', false);
        xq(const Offset(60, 60), '仕', true);
        xq(const Offset(120, -60), '炮', true);
        xq(const Offset(-120, 60), '車', false);
      case 'vua':
        canvas.drawRect(const Rect.fromLTWH(-400, -300, 800, 600), Paint()..color = kSquareLight);
        for (var r = -4; r < 4; r++) {
          for (var c = -5; c < 5; c++) {
            if ((r + c).isEven) canvas.drawRect(Rect.fromLTWH(c * 60, r * 60, 60, 60), Paint()..color = kSquareDark);
          }
        }
        for (final (x, y, p) in [(-1, -1, K), (0, 0, N), (-1, 0, -Q), (0, -1, -R), (1, 0, R), (-2, -1, -N)]) {
          paintChessPiece(canvas, p, Rect.fromLTWH(x * 60.0 + 1, y * 60.0 + 1, 58, 58));
        }
      case 'up':
        lines(0);
        down(Offset.zero, true);
        down(const Offset(60, 60), true);
        down(const Offset(-60, -60), false);
        xq(const Offset(60, -60), '俥', true);
        xq(const Offset(-60, 60), '馬', false);
        down(const Offset(120, 0), true);
        down(const Offset(-120, 0), false);
      case 'caro':
        lines(30);
        for (final (x, y, v) in [(-1, -1, 1), (0, 0, 1), (1, 1, 1), (0, -1, -1), (-1, 0, -1), (1, 0, -1), (-2, 1, -1), (2, -1, 1)]) {
          final o = Offset(x * 60.0, y * 60.0);
          final p = Paint()
            ..color = v > 0 ? kCaroX : kCaroO
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 7;
          if (v > 0) {
            canvas.drawLine(o + const Offset(-15, -15), o + const Offset(15, 15), p);
            canvas.drawLine(o + const Offset(15, -15), o + const Offset(-15, 15), p);
          } else {
            canvas.drawCircle(o, 16, p);
          }
        }
      default:
        lines(0);
        for (final (x, y, b) in [(0, 0, true), (1, 0, false), (0, 1, true), (-1, 0, false), (0, -1, false), (1, 1, true), (-1, -1, true), (2, 0, true), (-2, 1, false)]) {
          final o = Offset(x * 60.0, y * 60.0);
          disc(o, Colors.transparent, b ? const [Color(0xFF6A6560), Color(0xFF1C1917)] : const [Color(0xFFFFFFFF), Color(0xFFD9D2C4)]);
        }
    }
  }

  @override
  bool shouldRepaint(HubArt old) => old.id != id || old.pal != pal;
}
