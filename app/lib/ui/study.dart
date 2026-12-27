// Thanh tua ván, học khai cuộc, phòng phân tích, sao lưu tiến độ.
import 'dart:convert';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/data.dart';
import '../engine/engine.dart';
import '../game/analysis.dart';
import '../game/controller.dart';
import 'home.dart';
import 'panels.dart';
import 'theme.dart';

Future<bool> confirmDialog(BuildContext context, String text, {String ok = 'Đồng ý', String? title}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: title == null ? null : Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Thôi')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
        ],
      ),
    ) ??
    false;

/// Mở bảng chia sẻ của iOS (Lưu vào Tệp, AirDrop, tin nhắn…); trả về false nếu lỗi
Future<bool> shareFile(BuildContext context, String name, String text, String mime) async {
  // iPad cần biết bảng chia sẻ mọc ra từ đâu
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  try {
    final r = await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(text), mimeType: mime)],
        fileNameOverrides: [name],
        sharePositionOrigin: origin,
      ),
    );
    return r.status != ShareResultStatus.unavailable;
  } catch (_) {
    return false;
  }
}

/// iPhone dọc: bàn cờ và các thẻ nằm chung một cột cuộn, nên phải đưa bàn cờ trở lại tầm mắt.
/// Màn hình rộng (iPad, iPhone ngang) bàn cờ luôn đứng yên.
void showBoard(BuildContext context) {
  if (MediaQuery.sizeOf(context).width >= 600) return;
  Scrollable.maybeOf(context)?.position.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
}

String _today() => DateTime.now().toIso8601String().substring(0, 10);

// ---------- Thanh điều khiển dưới bàn cờ ----------
class NavBar extends StatelessWidget {
  final GameController g;
  const NavBar({super.key, required this.g});
  static const height = 52.0;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal, ok = g.navOk, at = g.navPos, len = g.navLen;
    Widget b(IconData i, String tip, VoidCallback? f, {bool on = false}) => Expanded(
      child: IconButton(
        tooltip: tip,
        onPressed: f,
        icon: Icon(i, size: 24),
        color: on ? pal.accent : pal.ink,
        disabledColor: pal.muted.withValues(alpha: 0.4),
      ),
    );
    return SizedBox(
      height: height,
      child: Row(
        children: [
          b(Icons.swap_vert, 'Xoay bàn', g.flipBoard, on: g.flip),
          b(Icons.first_page, 'Về đầu', ok && at > 0 ? () => g.navGo(0) : null),
          b(Icons.chevron_left, 'Lùi một nước', ok && at > 0 ? () => g.navGo(at - 1) : null),
          b(
            g.autoPlaying ? Icons.pause_circle_outline : Icons.play_circle_outline,
            g.autoPlaying ? 'Dừng phát' : 'Tự phát ván',
            ok && len > 0 ? g.autoPlay : null,
            on: g.autoPlaying,
          ),
          b(Icons.chevron_right, 'Tiến một nước', ok && at < len ? () => g.navGo(at + 1) : null),
          b(Icons.last_page, 'Tới cuối', ok && at < len ? () => g.navGo(len) : null),
          if (g.canOpenAnalysis) b(Icons.manage_search, 'Phân tích thế này', () => _analyze(context)),
        ],
      ),
    );
  }

  Future<void> _analyze(BuildContext context) async {
    if (g.analysisHasMoves &&
        !await confirmDialog(context, 'Thay ván đang có trong phòng phân tích bằng thế cờ này?', ok: 'Thay')) {
      return;
    }
    await g.openAnalysisHere();
  }
}

// ---------- Học khai cuộc ----------
class CourseCard extends StatelessWidget {
  final GameController g;
  const CourseCard({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal, cs = g.cs;
    if (cs.line == null) {
      return AppCard(
        title: 'Giáo trình',
        child: cs.failed && cs.data == null ? const Text('Không tải được giáo trình.') : const Center(child: CircularProgressIndicator()),
      );
    }
    final lines = cs.ch!.lines.toList();
    final known = lines.where((l) => g.csStatus(l.id) == LineStatus.known).length;
    final learn = lines.where((l) => g.csStatus(l.id) == LineStatus.learn).length;
    final due = g.csDue.length;
    final canFrom = cs.drill == null && cs.ply > 0 && cs.ply < cs.moves.length;
    return AppCard(
      title: 'Giáo trình',
      trailing: Text('Đã thuộc $known/${lines.length}', style: smallStyle(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (due > 0) ...[
            AppButton(label: 'Ôn $due biến đến hạn', icon: Icons.event_repeat, compact: true, color: pal.cBest, onPressed: () => _train(context, g.csReviewDue)),
            const SizedBox(height: 8),
          ],
          SelectField(text: cs.ch!.title, onTap: () => _pickChapter(context)),
          const SizedBox(height: 8),
          SelectField(text: 'Bài ${cs.ch!.lessons.indexOf(cs.ls!) + 1}: ${cs.ls!.title}', onTap: () => _pickLesson(context)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  if (known > 0) Expanded(flex: known, child: ColoredBox(color: pal.cBest, child: const SizedBox.expand())),
                  if (learn > 0) Expanded(flex: learn, child: ColoredBox(color: pal.cInacc, child: const SizedBox.expand())),
                  if (lines.length > known + learn)
                    Expanded(flex: lines.length - known - learn, child: ColoredBox(color: pal.line, child: const SizedBox.expand())),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < cs.ls!.lines.length; i++) _line(context, i),
          const SizedBox(height: 10),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: RED, label: Text('Luyện bên Đỏ')),
              ButtonSegment(value: BLACK, label: Text('Luyện bên Đen')),
            ],
            selected: {cs.side},
            onSelectionChanged: (s) => g.csSetSide(s.first),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: AppButton(label: 'Luyện từ đầu', primary: true, onPressed: () => _train(context, g.csStart))),
              const SizedBox(width: 8),
              Expanded(child: AppButton(label: 'Luyện từ đây', onPressed: canFrom ? () => _train(context, () => g.csStart(cs.ply)) : null)),
            ],
          ),
          const SizedBox(height: 12),
          _NoteField(key: ValueKey(cs.line!.id), g: g, id: cs.line!.id),
        ],
      ),
    );
  }

  void _train(BuildContext context, void Function() start) {
    start();
    showBoard(context);
  }

  Widget _line(BuildContext context, int i) {
    final pal = context.pal, cs = g.cs, l = cs.ls!.lines[i], st = g.csStatus(l.id), on = l == cs.line;
    final color = switch (st) {
      LineStatus.fresh => pal.muted,
      LineStatus.learn => pal.cInacc,
      LineStatus.known => pal.cBest,
    };
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => g.csOpen(cs.ch!, cs.ls!, l),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: on ? pal.surface2 : null,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? pal.accent : Colors.transparent, width: 1.5),
        ),
        child: Row(
          children: [
            Icon(st == LineStatus.fresh ? Icons.circle_outlined : Icons.circle, size: 12, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Biến ${i + 1}  ', style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: g.csLineLabel(cs.ls!, i)),
                  ],
                ),
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
            const SizedBox(width: 8),
            Text(g.csIsDue(l.id, cs.side) ? 'Cần ôn' : st.label, style: smallStyle(context)),
          ],
        ),
      ),
    );
  }

  void _pickChapter(BuildContext context) => showPickerSheet<Chapter>(
    context,
    title: 'Chương',
    items: [for (final c in g.cs.data!.chapters) (c, c.title, '${c.lessons.length} bài · ${c.lines.length} biến')],
    selected: g.cs.ch,
    onPick: (c) => g.csOpen(c, c.lessons.first, c.lessons.first.lines.first),
  );

  void _pickLesson(BuildContext context) => showPickerSheet<Lesson>(
    context,
    title: 'Bài học',
    items: [for (final (i, l) in g.cs.ch!.lessons.indexed) (l, '${i + 1}. ${l.title}', '${l.lines.length} biến')],
    selected: g.cs.ls,
    onPick: (l) => g.csOpen(g.cs.ch!, l, l.lines.first),
  );
}

class _NoteField extends StatefulWidget {
  final GameController g;
  final String id;
  const _NoteField({super.key, required this.g, required this.id});
  @override
  State<_NoteField> createState() => _NoteFieldState();
}

class _NoteFieldState extends State<_NoteField> {
  late final _c = TextEditingController(text: widget.g.cs.notes[widget.id] ?? '');
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    minLines: 2,
    maxLines: 5,
    maxLength: 2000,
    onChanged: (v) => widget.g.csSetNote(widget.id, v),
    onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    style: const TextStyle(fontSize: 13.5),
    decoration: fieldStyle(context, label: 'Ghi chú của bạn cho biến này', hint: 'Ý chính, nước hay quên…'),
  );
}

InputDecoration fieldStyle(BuildContext context, {String? label, String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  counterText: '',
  isDense: true,
  filled: true,
  fillColor: context.pal.surface2,
  floatingLabelBehavior: FloatingLabelBehavior.always,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: context.pal.line),
  ),
);

// ---------- Phòng phân tích ----------
class AnalysisCard extends StatelessWidget {
  final GameController g;
  const AnalysisCard({super.key, required this.g});

  @override
  Widget build(BuildContext context) {
    final an = g.an, pal = context.pal;
    if (an.root == null) return const SizedBox.shrink();
    if (an.setup != null) return _SetupCard(g: g);
    final over = g.pos.legalMoves().isEmpty, kids = an.at.kids;
    return AppCard(
      title: 'Máy phân tích',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopupMenuButton<int>(
            initialValue: an.ms,
            onSelected: g.anSetMs,
            tooltip: 'Thời gian nghĩ',
            itemBuilder: (_) => [for (final m in const [500, 1000, 2000]) PopupMenuItem(value: m, child: Text(_ms(m)))],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Text('${_ms(an.ms)} ▾', style: TextStyle(fontSize: 13.5, color: pal.ink)),
            ),
          ),
          Switch.adaptive(value: an.on, onChanged: (_) => g.anToggle(), activeTrackColor: pal.accent),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 150),
            child: over
                ? Text('Ván đã kết thúc ở thế này.', style: smallStyle(context))
                : !an.on
                ? Text('Bật máy để xem các phương án.', style: smallStyle(context))
                : an.res == null
                ? const Align(alignment: Alignment.topLeft, child: BusyDots())
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, x) in an.res!.multi.take(3).indexed) _pv(context, i, x),
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 8),
                        child: Text(
                          '${an.resRemote ? 'Pikafish' : 'Engine trong app'} · độ sâu ${an.res!.depth} · điểm dương: Đỏ hơn, âm: Đen hơn (đơn vị: Tốt).',
                          style: smallStyle(context),
                        ),
                      ),
                    ],
                  ),
          ),
          if (kids.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Nhánh:', style: smallStyle(context)),
                  for (final (i, k) in kids.indexed)
                    AppButton(label: g.pos.moveName(k.m), compact: true, primary: i == an.at.sel, onPressed: () => g.anBranch(i)),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(child: AppButton(label: 'Xếp thế cờ', compact: true, onPressed: () => _setup(context))),
              const SizedBox(width: 8),
              Expanded(child: AppButton(label: 'Đánh với máy', compact: true, onPressed: over ? null : () => _play(context))),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: AppButton(label: 'Bàn mới', compact: true, onPressed: () => _new(context))),
              const SizedBox(width: 8),
              Expanded(child: AppButton(label: 'Xoá nước', compact: true, onPressed: an.ply == 0 ? null : () => _cut(context))),
            ],
          ),
          const SizedBox(height: 12),
          _AnImport(g: g),
        ],
      ),
    );
  }

  static String _ms(int m) => m == 500 ? '0,5 giây' : '${m ~/ 1000} giây';

  Widget _pv(BuildContext context, int i, PvLine x) {
    final names = g.anPvNames(x), pal = context.pal;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => g.anMove(x.move),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 62, child: Text(g.anScore(x.score), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: names.firstOrNull ?? '',
                      style: TextStyle(fontWeight: FontWeight.w700, color: i == 0 ? pal.cBest : kArrowAlt),
                    ),
                    if (names.length > 1) TextSpan(text: ' → ${names.skip(1).join(' · ')}'),
                  ],
                ),
                style: TextStyle(fontSize: 13, height: 1.4, color: pal.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _setup(BuildContext context) {
    showBoard(context);
    g.setupBegin();
  }

  Future<void> _new(BuildContext context) async {
    if (g.analysisHasMoves && !await confirmDialog(context, 'Bỏ các nước đang có để bắt đầu lại?', ok: 'Bàn mới')) return;
    g.anNew();
  }

  Future<void> _cut(BuildContext context) async {
    if (g.an.at.kids.isNotEmpty && !await confirmDialog(context, 'Xoá nước này và mọi nước sau nó?', ok: 'Xoá')) return;
    g.anCut();
  }

  Future<void> _play(BuildContext context) async {
    if (g.savedGameInProgress &&
        !await confirmDialog(context, 'Bỏ ván đang chơi với máy để đánh tiếp từ thế này?', ok: 'Đánh tiếp')) {
      return;
    }
    await g.anPlay();
  }
}

class _AnImport extends StatefulWidget {
  final GameController g;
  const _AnImport({required this.g});
  @override
  State<_AnImport> createState() => _AnImportState();
}

class _AnImportState extends State<_AnImport> {
  final _c = TextEditingController();
  String _msg = '';
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final g = widget.g;
    if (g.analysisHasMoves && !await confirmDialog(context, 'Thay ván đang có bằng nội dung vừa dán?', ok: 'Thay')) return;
    final r = g.anImport(_c.text);
    if (r.ok) _c.clear();
    if (mounted) setState(() => _msg = r.msg);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.g.pos.toFen()));
    if (mounted) setState(() => _msg = 'Đã chép FEN.');
  }

  Future<void> _share(BuildContext c) async {
    final ok = await shareFile(c, 'ky-pho-${_today()}.txt', widget.g.anExport(), 'text/plain');
    if (!ok && mounted) setState(() => _msg = 'Không mở được bảng chia sẻ.');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _c,
        minLines: 2,
        maxLines: 5,
        style: const TextStyle(fontSize: 13.5),
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        decoration: fieldStyle(context, label: 'Nhập FEN hoặc biên bản', hint: 'Dán FEN hoặc các nước đi…'),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(child: AppButton(label: 'Nhập', primary: true, compact: true, onPressed: _import)),
          const SizedBox(width: 6),
          Expanded(child: AppButton(label: 'Chép FEN', compact: true, onPressed: _copy)),
          const SizedBox(width: 6),
          Expanded(
            child: Builder(builder: (c) => AppButton(label: 'Lưu kỳ phổ', compact: true, onPressed: () => _share(c))),
          ),
        ],
      ),
      if (_msg.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(_msg, style: TextStyle(fontSize: 12.5, color: context.pal.cMistake)),
        ),
    ],
  );
}

class _SetupCard extends StatelessWidget {
  final GameController g;
  const _SetupCard({required this.g});

  @override
  Widget build(BuildContext context) {
    final u = g.an.setup!, pal = context.pal;
    Widget piece(int p) => Expanded(
      child: Semantics(
        button: true,
        selected: u.tool == p,
        label: '${nameOf(p)} ${sideName(sgn(p))}',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => g.setupTool(p),
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              margin: const EdgeInsets.all(2),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kPieceBg,
                border: Border.all(color: u.tool == p ? kArrowBest : kPieceEdge, width: u.tool == p ? 4 : 2.5),
              ),
              child: Text(
                pieceLabel(p, g.opt.han),
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: g.opt.han ? kHanFont : kFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 19,
                  height: 1.1,
                  color: p > 0 ? kRed : kBlack,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Widget row(Widget a, Widget b) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [Expanded(child: a), const SizedBox(width: 8), Expanded(child: b)]),
    );
    return AppCard(
      title: 'Xếp thế cờ',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in const [1, -1]) Row(children: [for (final t in const [K, A, B, N, R, C, P]) piece(t * s)]),
          row(
            AppButton(label: 'Tẩy quân', compact: true, color: u.tool == 0 ? pal.cBest : null, onPressed: () => g.setupTool(0)),
            AppButton(label: '${sideName(u.pos.side)} đi trước ⇄', compact: true, onPressed: g.setupSide),
          ),
          row(
            AppButton(label: 'Bàn trống', compact: true, onPressed: g.setupEmpty),
            AppButton(label: 'Bàn ban đầu', compact: true, onPressed: g.setupStart),
          ),
          row(
            AppButton(label: 'Huỷ', compact: true, onPressed: g.setupCancel),
            AppButton(label: 'Xong', compact: true, primary: true, onPressed: u.err != null ? null : () => _done(context)),
          ),
        ],
      ),
    );
  }

  Future<void> _done(BuildContext context) async {
    if (g.analysisHasMoves && !await confirmDialog(context, 'Bỏ các nước đang có để phân tích thế cờ mới?', ok: 'Xong')) return;
    g.setupDone();
  }
}

// ---------- Sao lưu ----------
class BackupTile extends StatefulWidget {
  final GameController g;
  const BackupTile({super.key, required this.g});
  @override
  State<BackupTile> createState() => _BackupTileState();
}

class _BackupTileState extends State<BackupTile> {
  String _msg = 'Tiến độ chỉ nằm trên máy này. Sao lưu ra file để chuyển máy; file dùng chung được với co.halle.biz.';

  void _say(String t) {
    if (mounted) setState(() => _msg = t);
  }

  Future<void> _save(BuildContext c) async {
    final ok = await shareFile(c, 'co-tuong-tien-do-${_today()}.json', widget.g.backupJson(), 'application/json');
    if (!ok) _say('Không mở được bảng chia sẻ.');
  }

  Future<void> _restore() async {
    String text;
    try {
      final f = await fs.openFile(
        acceptedTypeGroups: const [
          fs.XTypeGroup(label: 'JSON', extensions: ['json'], uniformTypeIdentifiers: ['public.json']),
        ],
      );
      if (f == null) return;
      if (await f.length() > 5000000) return _say('File quá lớn.');
      text = await f.readAsString();
    } catch (_) {
      return _say('Không đọc được file này.');
    }
    final b = widget.g.readBackup(text);
    if (b == null) return _say('Đây không phải file sao lưu của Cờ Tướng.');
    if (!mounted) return;
    final d = b.saved?.toLocal();
    final yes = await confirmDialog(
      context,
      '${d != null ? 'Bản sao lưu ngày ${d.day}/${d.month}/${d.year}: ' : ''}'
      '${b.count('solved')} bài đã giải, ${b.count('review')} thẻ ôn lỗi, ${b.count('course')} biến khai cuộc.'
      '${b.bad.isNotEmpty ? '\nBỏ qua phần không dùng được: ${b.bad.join(', ')}.' : ''}'
      '\n\nTiến độ hiện tại trên máy này sẽ bị thay thế.',
      title: 'Khôi phục tiến độ?',
      ok: 'Khôi phục',
    );
    if (!yes) return;
    await widget.g.applyBackup(b);
    _say('Đã khôi phục tiến độ.');
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Builder(
                builder: (c) => AppButton(label: 'Sao lưu tiến độ', icon: Icons.ios_share, compact: true, onPressed: () => _save(c)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: AppButton(label: 'Khôi phục', icon: Icons.restore, compact: true, onPressed: _restore)),
          ],
        ),
        const SizedBox(height: 6),
        Text(_msg, style: smallStyle(context)),
      ],
    ),
  );
}
