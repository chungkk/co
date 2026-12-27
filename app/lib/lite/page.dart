// Trang chơi chung của caro, cờ úp, cờ vây: iPhone xếp dọc, iPad và màn ngang có bảng bên cạnh.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/board.dart' show PieceWidget;
import '../ui/home.dart' show AppButton, Picker;
import '../ui/theme.dart';
import 'boards.dart';
import 'caro/caro.dart';
import 'lite.dart';
import 'up/up.dart';
import 'vay/engine.dart' show vayKomi, vayPts;
import 'vay/vay.dart';

class LitePage extends StatelessWidget {
  final LiteGame g;
  final String title;
  final VoidCallback? onHub;
  const LitePage({super.key, required this.g, required this.title, this.onHub});

  double get _aspect => g is UpGame ? 9 / 11 : 1;
  Widget get _board => switch (g) {
    final CaroGame x => CaroBoardView(g: x),
    final UpGame x => UpBoardView(g: x),
    final VayGame x => VayBoardView(g: x),
    _ => const SizedBox(),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: g,
    builder: (context, _) {
      final pal = context.pal, size = MediaQuery.sizeOf(context);
      return Scaffold(
        appBar: AppBar(
          leading: onHub == null ? null : IconButton(tooltip: 'Chọn môn cờ', icon: const Icon(Icons.grid_view_rounded), onPressed: onHub),
          titleSpacing: onHub == null ? 16 : 0,
          title: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
          actions: [
            TextButton.icon(
              onPressed: () => _ask(context, g.newGame),
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
              icon: const Icon(Icons.add_circle_outline, size: 20),
              label: const Text('Ván mới', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            IconButton(tooltip: 'Tùy chọn', icon: const Icon(Icons.tune), onPressed: () => _settings(context)),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth, h = box.maxHeight, bottom = MediaQuery.paddingOf(context).bottom;
              if (size.width > size.height && w >= 560) {
                final panel = w < 900 ? 280.0 : 360.0;
                final bw = math.max(200.0, math.min((h - 24) * _aspect, w - panel - 48));
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 12, 16),
                      child: SizedBox(width: bw, child: _board),
                    ),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: ListView(padding: EdgeInsets.fromLTRB(4, 4, 16, 24 + bottom), children: [_pickers(context), ..._panel(context, pal)]),
                      ),
                    ),
                  ],
                );
              }
              final wide = w >= 600;
              // iPhone: bàn cờ và các nút phải vừa một màn hình
              final bw = math.max(200.0, math.min(w - (wide ? 48 : 16), (h - (wide ? 330 : 210)) * _aspect));
              return ListView(
                padding: EdgeInsets.fromLTRB(wide ? 24 : 8, 4, wide ? 24 : 8, 24 + bottom),
                children: [
                  for (final x in [_pickers(context), _board, const SizedBox(height: 10), ..._panel(context, pal)])
                    Center(child: SizedBox(width: _isBoard(x) ? bw : math.max(bw, math.min(w - 16, 560)), child: x)),
                ],
              );
            },
          ),
        ),
      );
    },
  );

  static bool _isBoard(Widget x) => x is CaroBoardView || x is UpBoardView || x is VayBoardView;

  Future<void> _ask(BuildContext context, VoidCallback go) async {
    if (g.moves.length > 3 && !g.over) {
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
    go();
  }

  Widget _pickers(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Picker<int>(
            label: 'Chơi với',
            value: g.vsAi ? g.level : 0,
            items: {for (final e in LiteGame.levelNames.entries) e.key: 'Máy · ${e.value}', 0: 'Hai người một máy'},
            onChanged: g.setOpponent,
          ),
        ),
        if (g.vsAi) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Picker<int>(
              label: 'Bạn cầm',
              value: g.mySide,
              items: g is VayGame ? {1: g.side(1), -1: g.side(-1)} : {1: '${g.side(1)} (trước)', -1: '${g.side(-1)} (sau)'},
              onChanged: (s) {
                if (s != g.mySide) _ask(context, () => g.setSide(s));
              },
            ),
          ),
        ],
        if (g case final VayGame v) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Picker<int>(
              label: 'Bàn',
              value: v.n,
              items: const {9: '9×9', 13: '13×13', 19: '19×19'},
              onChanged: (n) {
                if (n != v.n) _ask(context, () => v.setSize(n));
              },
            ),
          ),
        ],
      ],
    ),
  );

  List<Widget> _panel(BuildContext context, Palette pal) {
    final st = g.stats;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
        child: Row(
          children: [
            Flexible(
              child: Text(
                g.status,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: g is UpGame && (g as UpGame).inCheck && !g.over ? pal.cBlunder : pal.ink),
              ),
            ),
            if (g.thinking || g.hinting)
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: pal.accent)),
              ),
          ],
        ),
      ),
      if (g case final UpGame u) _Captured(u),
      if (g case final VayGame v) _vayInfo(v, pal),
      if (g case final VayGame v when v.waiting)
        Row(
          children: [
            Expanded(child: AppButton(label: 'Xong, tính điểm', icon: Icons.check, primary: true, onPressed: v.confirmScore)),
            const SizedBox(width: 8),
            Expanded(child: AppButton(label: 'Đánh tiếp', icon: Icons.undo, onPressed: v.undo)),
          ],
        )
      else if (g.over)
        Row(
          children: [
            Expanded(child: AppButton(label: 'Ván mới', icon: Icons.refresh, primary: true, onPressed: g.newGame)),
            const SizedBox(width: 8),
            Expanded(child: AppButton(label: 'Đi lại', icon: Icons.undo, onPressed: g.canUndo ? g.undo : null)),
          ],
        )
      else
        Row(
          children: [
            Expanded(child: AppButton(label: 'Gợi ý', icon: Icons.lightbulb_outline, primary: true, onPressed: g.canHint ? g.askHint : null)),
            const SizedBox(width: 8),
            Expanded(child: AppButton(label: 'Đi lại', icon: Icons.undo, onPressed: g.canUndo ? g.undo : null)),
          ],
        ),
      if (!g.over && !g.waiting) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            if (g case final VayGame v) ...[
              Expanded(child: AppButton(label: 'Bỏ lượt', compact: true, onPressed: g.myTurn && !g.hinting ? () => g.play(-1) : null)),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(label: v.view != null || v.viewing ? 'Ẩn thế trận' : 'Xem thế trận', compact: true, onPressed: g.thinking ? null : v.toggleView),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: AppButton(label: 'Xin thua', compact: true, onPressed: g.moves.isEmpty ? null : () => _resign(context)),
            ),
          ],
        ),
      ],
      const SizedBox(height: 14),
      if (g.vsAi)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            'Với máy cấp ${LiteGame.levelNames[g.level]}: thắng ${st[0]}, thua ${st[1]}${st[2] > 0 ? ', hòa ${st[2]}' : ''}.',
            style: TextStyle(fontSize: 13, color: pal.muted),
          ),
        ),
      const SizedBox(height: 6),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => _rules(context),
          icon: const Icon(Icons.help_outline, size: 18),
          label: const Text('Luật chơi'),
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
        ),
      ),
    ];
  }

  Future<void> _resign(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xin thua ván này?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Chơi tiếp')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xin thua')),
        ],
      ),
    );
    if (ok == true) g.resign();
  }

  Widget _vayInfo(VayGame v, Palette pal) {
    final String t;
    if (v.scoring && !v.resigned) {
      final d = v.score.diff(vayKomi);
      t = 'Đen ${v.score.black} · Trắng ${v.score.white} + ${vayPts(vayKomi)} điểm bù · ${d > 0 ? 'Đen' : 'Trắng'} hơn ${vayPts(d.abs())}';
    } else if (v.view != null) {
      final d = v.viewLead;
      t = 'Ước lượng: ${d > 0 ? 'Đen' : 'Trắng'} đang hơn khoảng ${d.abs().round()} điểm (đã tính ${vayPts(vayKomi)} điểm bù).';
    } else {
      t = 'Đen bắt ${v.board.capB} · Trắng bắt ${v.board.capW} · Trắng được bù ${vayPts(vayKomi)} điểm';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
      child: Text(t, style: TextStyle(fontSize: 13.5, color: pal.muted)),
    );
  }

  void _settings(BuildContext context) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 600),
    backgroundColor: context.pal.surface,
    builder: (c) => ListenableBuilder(
      listenable: g,
      builder: (c, _) {
        Widget tog(String t, bool v, ValueChanged<bool> f, [String? sub]) => SwitchListTile.adaptive(
          value: v,
          onChanged: f,
          title: Text(t, style: const TextStyle(fontSize: 15)),
          subtitle: sub == null ? null : Text(sub, style: TextStyle(fontSize: 12.5, color: c.pal.muted)),
          activeTrackColor: c.pal.accent,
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
                if (g case final CaroGame x)
                  tog('Luật chặn hai đầu', x.block, (v) => _ask(c, () => x.setBlock(v)), 'Năm quân bị đối thủ chặn cả hai đầu thì chưa thắng. Đổi luật sẽ bắt đầu ván mới.'),
                if (g case final UpGame x) tog('Chữ Hán trên quân cờ', x.han, x.setHan, 'Tắt để hiện chữ cái: Tg, S, T, M, X, P, B'),
                if (g is! UpGame)
                  tog('Chạm hai lần để đánh', g.twoTap ?? _smallCells(c), g.setTwoTap, 'Lần đầu để ngắm, lần hai mới đặt quân. Đỡ đánh nhầm khi ô nhỏ.'),
                tog('Âm thanh và rung', g.sound, g.setSound),
              ],
            ),
          ),
        );
      },
    ),
  );

  bool _smallCells(BuildContext c) {
    final s = MediaQuery.sizeOf(c), n = g is VayGame ? (g as VayGame).n + 1.4 : 15.5;
    return s.shortestSide / n < 30;
  }

  void _rules(BuildContext context) => showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 600),
    backgroundColor: context.pal.surface,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Luật $title', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            for (final t in _ruleText)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(t, style: const TextStyle(fontSize: 15, height: 1.45)),
              ),
          ],
        ),
      ),
    ),
  );

  List<String> get _ruleText => switch (g) {
    CaroGame() => const [
      'Hai bên lần lượt đánh X và O vào ô trống. X đi trước.',
      'Ai có năm quân liền nhau trước theo hàng ngang, dọc hoặc chéo thì thắng. Hơn năm quân vẫn tính là thắng.',
      'Luật chặn hai đầu (bật trong Tùy chọn): năm quân bị quân đối thủ đứng sát ở cả hai đầu thì chưa thắng. Mép bàn không tính là chặn.',
    ],
    UpGame() => const [
      'Tướng để ngửa ở chỗ của mình. 15 quân còn lại của mỗi bên được xáo rồi đặt úp vào các chỗ của cờ tướng.',
      'Nước đầu của một quân úp đi theo chỗ nó đang đứng: đứng ở chỗ Mã thì đi như Mã. Đi xong quân được lật ra, từ đó đi theo đúng quân thật.',
      'Sĩ và Tượng đã lật được đi khắp bàn, Tượng được qua sông nhưng vẫn bị cản. Tướng không ra khỏi cung.',
      'Quân úp cũng chiếu và ăn quân theo chỗ nó đang đứng. Bắt được quân còn úp thì chỉ bên bắt biết đó là quân gì.',
      'Chiếu bí hoặc làm đối phương hết nước đi là thắng. Thế cờ lặp lại ba lần thì hòa; nếu một bên chiếu mãi thì bên đó thua. 60 nước liền không ăn, không lật quân cũng là hòa.',
    ],
    _ => [
      'Hai bên lần lượt đặt quân vào giao điểm trống, Đen đi trước. Quân đã đặt không di chuyển nữa.',
      'Các ô trống sát cạnh một nhóm quân là khí của nhóm đó. Nhóm hết khí thì bị bắt và nhấc khỏi bàn.',
      'Không được đặt quân vào chỗ hết khí, trừ khi nước đó bắt được quân. Không được lặp lại thế cờ cũ (luật cướp).',
      'Khi không còn gì để đánh, hai bên bỏ lượt. Bỏ lượt hai lần liền thì tính điểm: máy đánh dấu sẵn quân chết, bạn chạm để sửa nếu thấy sai.',
      'Điểm của mỗi bên là số quân còn sống cộng số ô trống mình vây được. Trắng đi sau nên được bù ${vayPts(vayKomi)} điểm.',
    ],
  };
}

/// Quân hai bên bắt được trong cờ úp. Quân bị bắt lúc còn úp: đấu máy thì chỉ hiện quân mình bắt, hết ván hiện hết.
class _Captured extends StatelessWidget {
  final UpGame g;
  const _Captured(this.g);
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget row(int sd) {
      final caps = sd > 0 ? g.capRed : g.capBlack;
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Text(g.vsAi ? (sd == g.mySide ? 'Bạn bắt' : 'Máy bắt') : '${g.side(sd)} bắt', style: TextStyle(fontSize: 13, color: pal.muted)),
            ),
            Expanded(
              child: SizedBox(
                height: 24,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final c in caps)
                      c.hidden && !g.over && !(g.vsAi && sd == g.mySide)
                          ? FaceDown(red: c.piece > 0, size: 24)
                          : Opacity(opacity: c.hidden ? 0.75 : 1, child: PieceWidget(piece: c.piece, size: 24, hanChars: g.han)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
      child: Column(children: [row(g.mySide), row(-g.mySide)]),
    );
  }
}
