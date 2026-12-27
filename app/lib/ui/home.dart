import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/engine.dart';
import '../game/analysis.dart';
import '../game/controller.dart';
import '../game/game_def.dart';
import 'board.dart';
import 'chess_pieces.dart';
import 'panels.dart';
import 'study.dart';
import 'theme.dart';

class HomePage extends StatelessWidget {
  final GameController g;

  /// Về màn chọn môn cờ
  final VoidCallback? onHub;
  const HomePage({super.key, required this.g, this.onHub});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) {
        final pal = context.pal;
        // chiều cao bàn phím ảo đang che (thân Scaffold đã trừ phần này)
        final kb = MediaQuery.viewInsetsOf(context).bottom;
        return HardwareKeys(
          g: g,
          child: Scaffold(
            appBar: AppBar(
              leading: onHub == null ? null : IconButton(tooltip: 'Chọn môn cờ', icon: const Icon(Icons.grid_view_rounded), onPressed: onHub),
              titleSpacing: onHub == null ? 16 : 0,
              title: Row(
                children: [
                  const Logo(size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(game.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
                        Text(
                          switch (g.mode) {
                            Mode.play => 'Luyện cùng máy, có thầy chỉ nước',
                            Mode.puzzle => game.puzzleTitle,
                            Mode.games => say('Ván đại sư'),
                            Mode.online => 'Chơi online với người khác',
                            Mode.course => 'Học khai cuộc',
                            Mode.analysis => 'Phòng phân tích',
                          },
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: pal.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                if (g.mode == Mode.play)
                  TextButton.icon(
                    onPressed: () => _confirmNewGame(context),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                    label: const Text('Ván mới', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                IconButton(tooltip: 'Tùy chọn', icon: const Icon(Icons.tune), onPressed: () => showSettings(context, g)),
                const SizedBox(width: 4),
              ],
            ),
            body: SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth, h = box.maxHeight;
                  // theo cỡ cửa sổ, không theo phần còn trống: bàn phím ảo mở lên không được đổi bố cục
                  if (_useRail(context)) return _landscape(context, w, h, kb);
                  if (w >= 600) return _tabletPortrait(context, w, h, kb);
                  return _phone(context, w, h + kb);
                },
              ),
            ),
            bottomNavigationBar: _useRail(context) ? null : _bottomNav(),
          ),
        );
      },
    );
  }

  bool _useRail(BuildContext context) {
    final s = MediaQuery.sizeOf(context);
    return s.width > s.height && s.width >= 600;
  }

  List<(IconData, IconData, String)> get _dest => [
    (Icons.sports_esports_outlined, Icons.sports_esports, 'Đấu máy'),
    (Icons.school_outlined, Icons.school, 'Khai cuộc'),
    (Icons.extension_outlined, Icons.extension, game.puzzleTab),
    (Icons.menu_book_outlined, Icons.menu_book, game.gamesTab),
    (Icons.manage_search_outlined, Icons.manage_search, 'Phân tích'),
    (Icons.public_outlined, Icons.public, 'Online'),
  ];

  Widget _bottomNav() => NavigationBar(
    height: 64,
    selectedIndex: g.mode.index,
    onDestinationSelected: (i) => g.setMode(Mode.values[i]),
    destinations: [for (final d in _dest) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3)],
  );

  Widget _rail(BuildContext context, {required bool extended}) {
    final pal = context.pal;
    return NavigationRail(
      backgroundColor: pal.surface,
      extended: extended,
      minExtendedWidth: 200,
      selectedIndex: g.mode.index,
      onDestinationSelected: (i) => g.setMode(Mode.values[i]),
      scrollable: true, // iPhone ngang thấp hơn 6 mục
      labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
      indicatorColor: pal.accent.withValues(alpha: 0.15),
      selectedLabelTextStyle: TextStyle(fontFamily: kFont, fontSize: 13, fontWeight: FontWeight.w700, color: pal.ink),
      unselectedLabelTextStyle: TextStyle(fontFamily: kFont, fontSize: 13, fontWeight: FontWeight.w500, color: pal.muted),
      destinations: [for (final d in _dest) NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3))],
    );
  }

  bool get _hasEval => g.mode == Mode.play || (g.mode == Mode.analysis && g.an.on && g.an.setup == null);

  Widget _boardBlock({required double maxWidth}) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: maxWidth),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BoardView(g: g),
        NavBar(g: g),
        if (_hasEval)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: EvalBar(g: g),
          ),
      ],
    ),
  );

  // iPad để xa mắt hơn: chữ ở các bảng to thêm một chút, vẫn theo cỡ chữ người dùng đặt trong máy
  Widget _panelText(BuildContext context, Widget child) {
    final short = MediaQuery.sizeOf(context).shortestSide;
    if (short < 700) return child;
    final base = MediaQuery.textScalerOf(context).scale(14) / 14;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(base * (short >= 1000 ? 1.12 : 1.05))),
      child: child,
    );
  }

  // iPhone dọc, cửa sổ hẹp trên iPad: một cột cuộn
  Widget _phone(BuildContext context, double w, double h) {
    var boardW = double.infinity;
    // nửa màn hình iPad rộng gần bằng chiều cao: chừa chỗ cho nút gợi ý và lời thầy bên dưới bàn cờ
    if (w >= 480) boardW = math.max(320, (h - 250) * boardAspect);
    // đang xếp thế cờ: thu bàn lại để thấy cả hai hàng quân chọn
    if (g.mode == Mode.analysis && g.an.setup != null) boardW = 330;
    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
      children: [
        Center(child: _boardBlock(maxWidth: boardW)),
        const SizedBox(height: 10),
        ..._controls(),
        const SizedBox(height: 12),
        // cấp độ ít khi đổi: để dưới, nhường chỗ cho nút Gợi ý hiện trọn trên màn hình đầu
        if (g.mode == Mode.play) PlayControls(g: g),
        ..._details(),
      ],
    );
  }

  // iPad dọc: bàn cờ đứng yên phía trên, bên dưới là hai cột cuộn riêng
  Widget _tabletPortrait(BuildContext context, double w, double h, double kb) {
    final reserve = h >= 1100 ? 440.0 : 400.0;
    final boardW = math.max(240.0, math.min(math.min(w - 48, 760.0), (h - reserve) * boardAspect));
    Widget col(String key, List<Widget> children, EdgeInsets pad) => Expanded(
      child: ListView(key: PageStorageKey('$key-${g.mode.name}'), primary: false, padding: pad, children: children),
    );
    return Column(
      children: [
        // đang gõ chữ: nhường chỗ của bàn cờ cho hai cột, không thì ô nhập bị bàn phím che
        Offstage(
          offstage: kb > 0,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: Column(
              children: [
                if (g.mode == Mode.play)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: math.max(boardW, 560)),
                    child: PlayControls(g: g),
                  ),
                _boardBlock(maxWidth: boardW),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: _panelText(
            context,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                col('dieu-khien', _controls(), const EdgeInsets.fromLTRB(24, 4, 8, 24)),
                col('chi-tiet', _details(), const EdgeInsets.fromLTRB(8, 4, 24, 24)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Ngang: thanh chế độ bên trái, bàn cờ cao hết màn hình, bảng bên phải
  Widget _landscape(BuildContext context, double w, double h, double kb) {
    final extended = w >= 1200;
    final railW = extended ? 200.0 : 96.0;
    final evalH = NavBar.height + (_hasEval ? 24.0 : 0.0);
    // tính theo chiều cao khi không có bàn phím ảo: gõ chữ thì bàn cờ giữ nguyên cỡ, chỉ bị che phần dưới
    var boardW = (h + kb - 24 - evalH) * boardAspect;
    final panelW = (w - railW - boardW - 48).clamp(0.0, 520.0);
    // cửa sổ hẹp gần vuông: nhường thêm bề ngang cho bàn cờ
    final minPanel = w < 900 ? 290.0 : 340.0;
    if (panelW < minPanel) boardW = math.max(240, w - railW - minPanel - 48);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rail(context, extended: extended),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SingleChildScrollView(
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 16),
                child: _boardBlock(maxWidth: boardW),
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: _panelText(
                    context,
                    ListView(
                      key: PageStorageKey('bang-${g.mode.name}'),
                      primary: false,
                      padding: const EdgeInsets.fromLTRB(8, 4, 16, 24),
                      children: [
                        if (g.mode == Mode.play) PlayControls(g: g),
                        ..._controls(),
                        const SizedBox(height: 12),
                        ..._details(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _controls() => [
    StatusLine(g: g),
    const SizedBox(height: 8),
    if (const [Mode.play, Mode.puzzle, Mode.games].contains(g.mode)) ...[
      ActionButtons(g: g),
      const SizedBox(height: 12),
    ], // không gợi ý khi chơi online
    if (g.mode == Mode.analysis) ...[AnalysisCard(g: g), const SizedBox(height: 12)], // kết quả máy phải thấy ngay dưới bàn cờ
    CoachCard(g: g),
    if (g.mode == Mode.online) ...[const SizedBox(height: 12), OnlineCard(g: g)],
  ];

  List<Widget> _details() => [
    if (g.mode == Mode.play) ProBookCard(g: g),
    if (g.mode == Mode.puzzle) PuzzleCard(g: g),
    if (g.mode == Mode.games) GamesCard(g: g),
    if (g.mode == Mode.course) CourseCard(g: g),
    if (g.mode != Mode.analysis && g.mode != Mode.online) const SizedBox(height: 12),
    MovesCard(g: g),
    const SizedBox(height: 12),
    if (g.mode == Mode.play) ...[ImportCard(g: g), const SizedBox(height: 12)],
    const Credits(),
  ];

  Future<void> _confirmNewGame(BuildContext context) async {
    if (g.hist.length > 2 && g.result == null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Ván mới?'),
          content: const Text('Bỏ ván đang chơi và bắt đầu ván mới?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Thôi')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ván mới')),
          ],
        ),
      );
      if (ok != true) return;
    }
    g.newGame(); // theo bên đã chọn, không giữ bên của ván đánh tiếp/ván nhập/ván online vừa phân tích
  }
}

class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => game.id == 'vua'
      ? Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: kSquareDark, borderRadius: BorderRadius.circular(size * 0.24)),
          child: ChessPiece(piece: 5, size: size * 0.86),
        )
      : _general();

  Widget _general() => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: kPieceBg,
      border: Border.all(color: kRed, width: size * 0.07),
      boxShadow: const [BoxShadow(color: Color(0x223C230A), blurRadius: 6, offset: Offset(0, 2))],
    ),
    child: Text(
      '帥',
      textScaler: TextScaler.noScaling,
      style: TextStyle(fontFamily: kHanFont, fontWeight: FontWeight.w700, fontSize: size * 0.52, color: kRed, height: 1),
    ),
  );
}

class PlayControls extends StatelessWidget {
  final GameController g;
  const PlayControls({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Picker<int>(
              label: 'Cấp độ',
              value: g.level,
              items: {for (var i = 1; i <= 5; i++) i: '$i · ${game.levels[i]!.name}'},
              onChanged: g.setLevel,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Picker<int>(
              label: 'Cầm quân',
              value: g.prefSide,
              items: {RED: '${game.red} (đi trước)', BLACK: game.black},
              onChanged: (s) {
                if (s != g.prefSide) g.setSide(s);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class Picker<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;
  const Picker({super.key, required this.label, required this.value, required this.items, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return PopupMenuButton<T>(
      initialValue: value,
      onSelected: onChanged,
      color: pal.surface,
      itemBuilder: (_) => [for (final e in items.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: pal.surface,
          border: Border.all(color: pal.line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 11, color: pal.muted)),
                  Text(
                    items[value] ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            Icon(Icons.expand_more, color: pal.muted, size: 20),
          ],
        ),
      ),
    );
  }
}

class EvalBar extends StatelessWidget {
  final GameController g;
  const EvalBar({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    var s = g.lastScore;
    if (g.result != null) s = g.result!.winner == 0 ? 0 : (g.result!.winner == g.userSide ? MATE : -MATE);
    final analysis = g.mode == Mode.analysis;
    final busy = analysis && (g.an.setup != null || (g.an.res == null && endScore(g.pos) == null));
    if (analysis) {
      // theo phía bên đi trước
      final r = g.an.res, end = endScore(g.pos);
      s = busy ? 0 : (end != null ? -end : (r == null || r.multi.isEmpty ? 0 : r.multi[0].score)) * g.pos.side;
    }
    final cs = clampS(s);
    final frac = 0.5 + 0.5 * _tanh(cs / 600);
    final text = busy
        ? '…'
        : analysis
        ? (cs.abs() < 40
              ? 'Cân bằng'
              : '${s > 0 ? game.red : game.black} ${s.abs() > MATE - 500 ? (g.an.res == null ? 'thắng' : 'sắp thắng') : 'ưu thế ${(cs.abs() / 100).toStringAsFixed(1)}'}')
        : s.abs() > MATE - 500
        ? (s > 0 ? 'Bạn sắp thắng' : 'Bạn sắp thua')
        : cs.abs() < 40
        ? 'Cân bằng'
        : '${cs > 0 ? 'Bạn ưu thế ' : 'Máy ưu thế '}${(cs.abs() / 100).toStringAsFixed(1)}';
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: pal.line, width: 1.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 10,
                child: Stack(
                  children: [
                    Container(color: const Color(0xFF2B211A)),
                    AnimatedFractionallySizedBox(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOut,
                      widthFactor: frac,
                      heightFactor: 1,
                      alignment: Alignment.centerLeft,
                      child: Container(color: const Color(0xFFF4E7CF)),
                    ),
                    Align(child: Container(width: 2, color: pal.accent.withValues(alpha: 0.6))),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 130,
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      ],
    );
  }

  static double _tanh(double x) {
    final a = math.exp((2 * x).clamp(-40.0, 40.0));
    return (a - 1) / (a + 1);
  }
}

class StatusLine extends StatefulWidget {
  final GameController g;
  const StatusLine({super.key, required this.g});
  @override
  State<StatusLine> createState() => _StatusLineState();
}

class _StatusLineState extends State<StatusLine> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g, pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Flexible(
            child: Text(
              say(g.statusText),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: g.statusAlert ? pal.cBlunder : pal.ink),
            ),
          ),
          if (g.statusThinking)
            FadeTransition(
              opacity: Tween(begin: 0.2, end: 1.0).animate(_blink),
              child: Container(
                margin: const EdgeInsets.only(left: 8),
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: pal.accent),
              ),
            ),
        ],
      ),
    );
  }
}

class ActionButtons extends StatelessWidget {
  final GameController g;
  const ActionButtons({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    final (pLabel, pIcon) = switch (g.mode) {
      Mode.games => ('Tiến', Icons.chevron_right),
      _ => ('Gợi ý', Icons.lightbulb_outline),
    };
    final (sLabel, sIcon) = switch (g.mode) {
      Mode.puzzle => ('Làm lại bài', Icons.replay),
      Mode.games => ('Lùi', Icons.chevron_left),
      _ => ('Đi lại', Icons.undo),
    };
    final primary = AppButton(
      label: pLabel,
      icon: pIcon,
      primary: true,
      onPressed: g.canHint ? g.primaryAction : null,
      trailingIcon: g.mode == Mode.games,
    );
    final secondary = AppButton(label: sLabel, icon: sIcon, onPressed: g.canUndo ? g.secondaryAction : null);
    return Row(
      children: [
        if (g.mode == Mode.games) ...[
          Expanded(child: secondary),
          const SizedBox(width: 8),
          Expanded(child: primary),
        ] else ...[
          Expanded(child: primary),
          const SizedBox(width: 8),
          Expanded(child: secondary),
        ],
      ],
    );
  }
}

class AppButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool primary, trailingIcon, compact;
  final VoidCallback? onPressed;
  final Color? color;
  const AppButton({
    super.key,
    required this.label,
    this.icon,
    this.primary = false,
    this.trailingIcon = false,
    this.compact = false,
    this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final bg = color ?? (primary ? pal.accent : pal.surface);
    final fg = primary || color != null ? Colors.white : pal.ink;
    final children = <Widget>[
      if (icon != null && !trailingIcon) Icon(icon, size: compact ? 18 : 20),
      if (icon != null && !trailingIcon && label.isNotEmpty) const SizedBox(width: 6),
      if (label.isNotEmpty) Flexible(child: Text(say(label), maxLines: 1, overflow: TextOverflow.ellipsis)),
      if (icon != null && trailingIcon && label.isNotEmpty) const SizedBox(width: 4),
      if (icon != null && trailingIcon) Icon(icon, size: compact ? 18 : 20),
    ];
    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: primary || color != null ? bg : pal.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 38 : 46),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: compact ? 13.5 : 15),
                child: IconTheme.merge(
                  data: IconThemeData(color: fg),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: children),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Credits extends StatelessWidget {
  const Credits({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Text(
      game.credits,
      style: TextStyle(fontSize: 11.5, color: context.pal.muted),
    ),
  );
}

Future<void> showSettings(BuildContext context, GameController g) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 600),
    backgroundColor: context.pal.surface,
    isScrollControlled: true,
    builder: (c) => ListenableBuilder(
      listenable: g,
      builder: (c, _) {
        final pal = c.pal;
        Widget tog(String t, bool v, ValueChanged<bool> f, {String? sub}) => SwitchListTile.adaptive(
          value: v,
          onChanged: f,
          title: Text(t, style: const TextStyle(fontSize: 15)),
          subtitle: sub == null ? null : Text(sub, style: TextStyle(fontSize: 12.5, color: pal.muted)),
          activeTrackColor: pal.accent,
        );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text('Tùy chọn', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                tog('Hỏi lại khi tôi đi nước hỏng', g.opt.warn, (v) => g.setOptions(warn: v), sub: 'Chỉ áp dụng khi đấu với máy'),
                tog('Viền đỏ quân của tôi đang bị đe dọa', g.opt.threats, (v) => g.setOptions(threats: v)),
                tog(game.lookOption.$1, g.opt.look, (v) => g.setOptions(look: v), sub: game.lookOption.$2),
                tog('Âm thanh và rung', g.opt.sound, (v) => g.setOptions(sound: v)),
                BackupTile(g: g),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(switch (g.engine.remoteUsed) {
                    true => 'Máy chấm: ${game.engineName} trên máy chủ (mạnh, cần mạng).',
                    false => 'Máy chấm: engine trong app (không kết nối được máy chủ ${game.engineName}).',
                    null => 'Máy chấm: ${game.engineName} trên máy chủ khi có mạng, engine trong app khi không có mạng.',
                  }, style: TextStyle(fontSize: 13, color: pal.muted)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    game.notationHelp,
                    style: TextStyle(fontSize: 13, color: pal.muted),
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

/// Phím tắt cho bàn phím rời của iPad, giống bản web: ← → tua, H gợi ý, U đi lại, F xoay bàn.
class HardwareKeys extends StatelessWidget {
  final GameController g;
  final Widget child;
  const HardwareKeys({super.key, required this.g, required this.child});

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    // đang gõ trong ô nhập, hoặc phím tắt của hệ thống
    final f = FocusManager.instance.primaryFocus?.context;
    if (f != null && (f.widget is EditableText || f.findAncestorWidgetOfExactType<EditableText>() != null)) return KeyEventResult.ignored;
    final hw = HardwareKeyboard.instance;
    if (hw.isMetaPressed || hw.isControlPressed || hw.isAltPressed) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowRight) {
      final d = k == LogicalKeyboardKey.arrowRight ? 1 : -1, to = g.navPos + d;
      if (g.navOk && to >= 0 && to <= g.navLen) g.navGo(to);
      return KeyEventResult.handled; // không để mũi tên nhảy tiêu điểm sang nút khác
    }
    if (e is KeyRepeatEvent) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.keyF) {
      g.flipBoard();
    } else if (k == LogicalKeyboardKey.keyH && g.mode != Mode.games && g.canHint) {
      g.primaryAction();
    } else if (k == LogicalKeyboardKey.keyU && g.mode == Mode.play && g.canUndo) {
      g.secondaryAction();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(autofocus: true, onKeyEvent: _onKey, child: child);
}
