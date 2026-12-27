// Học khai cuộc, phòng phân tích, tua/tự phát ván, sao lưu (port từ site/js/app.js).
// Cùng định dạng lưu trữ với bản web nên file sao lưu dùng chung được.
part of 'controller.dart';

class CourseState {
  CourseData? data;
  bool failed = false;
  Chapter? ch;
  Lesson? ls;
  CourseLine? line;
  List<int> moves = [];
  int ply = 0;

  /// Đang luyện biến (null = đang xem)
  LineDrill? drill;
  int side = RED;

  /// Thẻ nhớ theo "mã biến:r|b" → {iv, due, reps, lapses, last}
  Map<String, Map<String, dynamic>> cards = {};
  Map<String, String> notes = {};
}

class LineDrill {
  final int from;
  int ok = 0, tot = 0, fails = 0, errs = 0;
  bool hinted = false;
  LineDrill(this.from);
}

enum LineStatus {
  fresh('Chưa học'),
  learn('Đang học'),
  known('Đã thuộc');

  final String label;
  const LineStatus(this.label);
}

/// Nút trong cây nước của phòng phân tích; [sel] = nhánh đang xem
class MoveNode {
  final int m;
  final List<MoveNode> kids = [];
  int sel = 0;
  MoveNode(this.m);
}

class SetupState {
  final Pos pos;
  String get fen => game.setupFen(pos.b, pos.side);

  /// Quân đang cầm (0 = tẩy, null = dời quân trên bàn)
  int? tool;
  int from = -1;
  String? err;
  SetupState(this.pos);
}

class AnalysisState {
  String? fen;
  MoveNode? root;
  List<MoveNode> line = [];
  int ply = 0, ms = 1000;
  bool on = true;
  SearchResult? res;
  bool resRemote = false;
  final Map<String, (SearchResult, bool)> cache = {};
  SetupState? setup;
  Timer? timer;
  ({String? fen, List<int> moves, int ply})? pending;
  MoveNode get at => ply > 0 ? line[ply - 1] : root!;
}

// ---------- Xoay bàn, tua, tự phát ván ----------
extension NavX on GameController {
  int get navLen => switch (mode) {
    Mode.games => gmMoves.length,
    Mode.course => cs.moves.length,
    Mode.analysis => an.line.length,
    _ => hist.length,
  };
  int get navPos => switch (mode) {
    Mode.games => gmPly,
    Mode.course => cs.ply,
    Mode.analysis => an.ply,
    _ => view >= 0 ? view : hist.length,
  };
  bool get navOk => switch (mode) {
    Mode.games => gmGame != null && !gmGuess,
    Mode.course => cs.line != null && cs.drill == null,
    Mode.analysis => an.root != null && an.setup == null,
    _ => hist.isNotEmpty && !const ['ai', 'confirm', 'analyze', 'demo'].contains(state),
  };
  bool get autoPlaying => _auto != null;

  void navGo(int k) {
    autoStop();
    _navGo(k);
  }

  void _navGo(int k) {
    if (!navOk) return;
    k = k.clamp(0, navLen);
    switch (mode) {
      case Mode.games:
        gmGoto(k);
      case Mode.course:
        csGoto(k);
      case Mode.analysis:
        anGoto(k);
      default:
        view = k < hist.length ? k : -1;
        selected = -1;
        moveSerial++;
        _render();
    }
  }

  void flipBoard() {
    flip = !flip;
    moveSerial++; // không chạy lại hiệu ứng nước cuối
    _render();
  }

  void autoStop() {
    if (_auto == null) return;
    _auto!.cancel();
    _auto = null;
    _render();
  }

  void autoPlay() {
    if (_auto != null) return autoStop();
    if (!navOk || navLen == 0) return;
    final m = mode, len = navLen;
    if (navPos >= len) _navGo(0);
    var at = navPos;
    void step() {
      // người dùng đã tua, đi nước hoặc đổi tab: thôi phát
      if (_disposed || mode != m || !navOk || navPos != at || navLen != len || at >= len) {
        _auto = null;
        _render();
        return;
      }
      at++;
      _auto = at < len ? Timer(const Duration(milliseconds: 1300), step) : null;
      _navGo(at);
    }

    _auto = Timer(const Duration(milliseconds: 500), step);
    _render();
  }

  /// Dựng thế cờ sau [ply] nước của [moves]; tiến đúng một nước thì bàn cờ chạy hiệu ứng
  void _setLine(Pos start, List<int> moves, int ply, {required bool forward}) {
    tok++;
    final p = start;
    hist = [];
    for (var k = 0; k < ply; k++) {
      final m = moves[k];
      hist.add(HistEntry(m, p.moveName(m), 'ai', p.clone()));
      p.make(m);
    }
    pos = p;
    view = -1;
    selected = -1;
    arrows = [];
    if (forward && hist.isNotEmpty) {
      final last = hist.last;
      _moved(p, last.m, last.before.captured(last.m) != 0);
    } else {
      moveSerial++;
    }
  }

  /// Danh sách nước hiển thị khi xem cả đường đi (học khai cuộc, phân tích); null: dùng [hist]
  ({List<(String, bool)> moves, int at, bool blackFirst})? get fullLine {
    if (mode == Mode.course && cs.line != null && cs.drill == null) {
      final p = Pos.start();
      return (
        moves: [
          for (final m in cs.moves)
            () {
              final n = p.moveName(m);
              p.make(m);
              return (n, false);
            }(),
        ],
        at: cs.ply,
        blackFirst: false,
      );
    }
    if (mode == Mode.analysis && an.root != null) {
      final p = _anStart(), first = p.side;
      var par = an.root!;
      return (
        moves: [
          for (final n in an.line)
            () {
              final r = (p.moveName(n.m), par.kids.length > 1);
              p.make(n.m);
              par = n;
              return r;
            }(),
        ],
        at: an.ply,
        blackFirst: first == BLACK,
      );
    }
    return null;
  }

  bool get canOpenAnalysis => switch (mode) {
    Mode.online || Mode.analysis => false,
    Mode.puzzle => pzCur != null,
    Mode.course => cs.line != null,
    Mode.games => gmGame != null,
    Mode.play => true,
  };

  /// Phòng phân tích đang có nước đi (cần hỏi trước khi thay)
  bool get analysisHasMoves {
    if (an.root != null) return an.root!.kids.isNotEmpty;
    try {
      return ((store.get<Map<String, dynamic>>('analysis', {})['tree'] as List)[2] as List).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Mở phòng phân tích từ ván/thế cờ đang xem ở chế độ khác
  Future<void> openAnalysisHere() async {
    if (!canOpenAnalysis) return;
    String? fen;
    var moves = [for (final h in hist) h.m];
    var ply = view >= 0 ? view : hist.length;
    if (mode == Mode.games) {
      if (gmGame!.fen != null) fen = _gmStart!.toFen();
      if (!gmGuess) moves = [...gmMoves];
    } else if (mode == Mode.course) {
      if (cs.drill == null) moves = [...cs.moves];
    } else if (mode == Mode.puzzle) {
      fen = pzCur!.fen;
    } else {
      fen = startFen;
    }
    // dữ liệu ván gốc có thể có nước hỏng ở cuối
    final p = fen == null ? Pos.start() : Pos.fromFen(fen);
    for (var i = 0; i < moves.length; i++) {
      if (!p.isLegal(moves[i])) {
        moves = moves.sublist(0, i);
        break;
      }
      p.make(moves[i]);
    }
    if (ply > moves.length) ply = moves.length;
    final was = flipped;
    an.pending = (fen: fen, moves: moves, ply: ply);
    await setMode(Mode.analysis);
    if (was != flipped) flipBoard();
  }
}

// ---------- Học khai cuộc: chương → bài → biến ----------
extension CourseX on GameController {
  String _csKey(String id, int side) => '$id:${side == RED ? 'r' : 'b'}';
  int _iv(Map<String, dynamic> c) => (c['iv'] as num).toInt();
  int _due(Map<String, dynamic> c) => (c['due'] as num).toInt();

  /// Thuộc = đi đúng trọn biến ở ít nhất hai kỳ ôn khác nhau
  LineStatus csStatus(String id) {
    final c = cs.cards[_csKey(id, cs.side)];
    return c == null
        ? LineStatus.fresh
        : _iv(c) >= 3
        ? LineStatus.known
        : LineStatus.learn;
  }

  bool csIsDue(String id, int side) {
    final c = cs.cards[_csKey(id, side)];
    return c != null && _due(c) <= _now();
  }

  (Chapter, Lesson, CourseLine)? _csFind(String id) {
    for (final ch in cs.data!.chapters) {
      for (final ls in ch.lessons) {
        for (final l in ls.lines) {
          if (l.id == id) return (ch, ls, l);
        }
      }
    }
    return null;
  }

  List<({String id, int side, int due})> get csDue {
    if (cs.data == null) return const [];
    final out = <({String id, int side, int due})>[];
    for (final e in cs.cards.entries) {
      final k = e.key.split(':'), side = k.last == 'r' ? RED : BLACK;
      if (_due(e.value) <= _now() && _csFind(k.first) != null) out.add((id: k.first, side: side, due: _due(e.value)));
    }
    return out..sort((a, b) => a.due.compareTo(b.due));
  }

  Future<void> _csEnter() async {
    state = 'cview';
    hist = [];
    pos = Pos.start();
    userSide = cs.side;
    cs.drill = null;
    moveSerial++;
    if (cs.data == null) {
      coach = Coach('Đang tải giáo trình…', busy: true);
      _render();
      try {
        cs.data = await loadCourse();
      } catch (_) {
        cs.failed = true;
        if (mode == Mode.course) {
          coach = Coach('Không tải được giáo trình', lines: ['Hãy mở lại tab này.']);
          _render();
        }
        return;
      }
      if (mode != Mode.course) return;
    }
    final c0 = cs.data!.chapters.first;
    final (ch, ls, line) = _csFind(store.get<String>('csLine', '')) ?? (c0, c0.lessons.first, c0.lessons.first.lines.first);
    csOpen(ch, ls, line);
  }

  void csOpen(Chapter ch, Lesson ls, CourseLine line) {
    autoStop();
    cs
      ..ch = ch
      ..ls = ls
      ..line = line
      ..drill = null
      ..moves = line.moves
      ..ply = 0;
    store.set('csLine', line.id);
    userSide = cs.side;
    csGoto(0);
  }

  void _csSet(int ply) {
    final fwd = ply == cs.ply + 1;
    cs.ply = ply;
    _setLine(Pos.start(), cs.moves, ply, forward: fwd);
  }

  String get csTitle => 'Biến ${cs.ls!.lines.indexOf(cs.line!) + 1} · ${cs.ls!.title}';

  /// Tên biến: nước đầu tiên khác với biến 1 của bài
  String csLineLabel(Lesson ls, int i) {
    if (i == 0) return 'Biến chính';
    final a = ls.lines[0].moves, b = ls.lines[i].moves, p = Pos.start();
    var k = 0;
    while (k < a.length && k < b.length && a[k] == b[k]) {
      p.make(b[k++]);
    }
    return k < b.length ? 'Nước ${k ~/ 2 + 1}, ${k.isOdd ? game.black : game.red}: ${p.moveName(b[k])}' : 'Dừng sớm hơn';
  }

  String _csStat(Pos p, int m) {
    final x = proMoves(p)?.where((y) => y.m == m).firstOrNull;
    return x == null
        ? ''
        : '${pct(x.share)} ván đại sư (${fmtInt(x.n)} ván), bên đi thắng ${pct(x.w / x.n)}, hòa ${pct(x.d / x.n)}.';
  }

  void csGoto(int ply) {
    _csSet(ply);
    state = 'cview';
    final lines = <String>[];
    if (ply == 0) {
      final c = cs.cards[_csKey(cs.line!.id, cs.side)];
      lines.add(
        '${cs.moves.length} nửa nước, lấy từ ván giải đấu. Bấm nút phát dưới bàn cờ để xem lần lượt từng nước, '
        'rồi "Luyện từ đầu" để tự đi lại theo trí nhớ.',
      );
      if (c != null) lines.add('Đã luyện ${c['reps']} lần · ${csStatus(cs.line!.id).label} · ${fmtDueAt(_due(c))}.');
    } else {
      final h = hist.last, st = _csStat(h.before, h.m);
      if (st.isNotEmpty) lines.add(st);
      lines.addAll(explain(h.before, h.m).map((x) => '• $x'));
      if (ply == cs.moves.length) lines.add('Hết biến. Từ đây ván cờ rẽ nhiều hướng: bấm nút kính lúp để tự phân tích tiếp.');
    }
    coach = Coach(ply == 0 ? csTitle : '${ply.isOdd ? game.red : game.black}: ${hist.last.name}', lines: lines);
    _render();
  }

  void csStart([int from = 0]) {
    if (cs.line == null) return;
    autoStop();
    // còn nước nào của bên mình từ đây không
    if (![for (var k = from; k < cs.moves.length; k++) k.isOdd ? BLACK : RED].contains(cs.side)) from = 0;
    cs.drill = LineDrill(from);
    userSide = cs.side;
    _csSet(from);
    coach = Coach(
      'Luyện: $csTitle',
      lines: [
        'Bạn cầm ${sideName(cs.side)}. Hãy đi đúng các nước của biến này.',
        if (from > 0) 'Luyện từ giữa biến để làm quen: lần này không tính vào lịch ôn.',
      ],
    );
    _csStep();
  }

  Future<void> _csStep() async {
    if (cs.ply >= cs.moves.length) return _csFinish();
    if (pos.side == cs.side) {
      state = 'user';
      cs.drill!.fails = 0;
      _render();
      return;
    }
    state = 'ai';
    _render();
    final t = tok;
    await Future.delayed(const Duration(milliseconds: 550));
    if (t != tok || mode != Mode.course || cs.drill == null) return;
    _csSet(cs.ply + 1);
    coach?.lines = [...coach!.lines.take(3), '${sideName(-cs.side)} đáp: ${hist.last.name}.'];
    _csStep();
  }

  void _onCourseMove(int m) {
    final d = cs.drill;
    if (d == null) return;
    final want = cs.moves[cs.ply], name = pos.moveName(m), st = _csStat(pos, m);
    if (m == want) {
      final clean = d.fails == 0;
      d.tot++;
      if (clean) d.ok++;
      _csSet(cs.ply + 1);
      coach = Coach('✓ $name', cls: clean ? 'best' : 'good', lines: [if (st.isNotEmpty) st]);
      _csStep();
      return;
    }
    final alt = _drillAccept(proMoves(pos) ?? const [], m);
    selected = -1;
    if (alt != null) {
      // nước đúng sách nhưng thuộc biến khác: không tính lỗi
      arrows = [Arrow(m, 'alt')];
      coach = Coach(
        '$name: đúng sách, nhưng thuộc biến khác',
        cls: 'book',
        lines: [st, 'Biến đang luyện đi nước khác. Hãy thử lại (không tính lỗi).'],
      );
    } else {
      d.fails++;
      d.errs++;
      arrows = [d.fails >= 2 ? Arrow(want, 'best') : Arrow(m, 'bad')];
      coach = Coach(
        '✗ $name: chưa đúng',
        cls: 'mistake',
        lines: [
          d.fails >= 2 ? 'Nước của biến này: ${pos.moveName(want)} (mũi tên xanh).' : 'Hãy thử lại. Bấm "Gợi ý" nếu chưa nhớ.',
        ],
      );
      _fx('fail');
    }
    _render();
  }

  void csHint() {
    final d = cs.drill;
    if (d == null || state != 'user') return;
    final want = cs.moves[cs.ply];
    d.hinted = true;
    d.fails = math.max(1, d.fails);
    arrows = [Arrow(want, 'best')];
    coach = Coach('💡 ${pos.moveName(want)}', lines: [for (final x in explain(pos, want)) '• $x']);
    _render();
  }

  void csStop() {
    cs.drill = null;
    csGoto(cs.ply);
  }

  void _csFinish() {
    final d = cs.drill!, perfect = d.errs == 0 && !d.hinted;
    cs.drill = null;
    final lines = ['Đi đúng ngay lần đầu ${d.ok}/${d.tot} nước.'];
    if (d.from == 0) {
      final c = cs.cards.putIfAbsent(_csKey(cs.line!.id, cs.side), () => {'iv': 0, 'due': 0, 'reps': 0, 'lapses': 0});
      final iv = _iv(c);
      c['reps'] = (c['reps'] as num).toInt() + 1;
      c['last'] = _now();
      if (!perfect) {
        c['iv'] = 0;
        c['lapses'] = (c['lapses'] as num).toInt() + 1;
        c['due'] = _now();
      } else if (_due(c) <= _now()) {
        // luyện trước hạn không đẩy lịch xa thêm
        final next = iv > 0 ? math.min(120, (iv * 2.5).round()) : 1;
        c['iv'] = next;
        c['due'] = _now() + next * GameController._day;
      }
      store.set('course', cs.cards);
      lines.add(
        perfect
            ? 'Trọn biến không lỗi. ${csStatus(cs.line!.id).label} · ${fmtDueAt(_due(c))}.'
            : 'Còn lỗi hoặc phải xem gợi ý nên biến này vẫn nằm trong danh sách cần ôn.',
      );
      if (perfect && _iv(c) < 3) lines.add('Đi đúng thêm một lần vào kỳ ôn tới thì được tính là đã thuộc.');
    }
    state = 'cview';
    coach = Coach(perfect ? '🏁 Thuộc bài!' : '🏁 Hết biến', cls: perfect ? 'best' : 'inacc', lines: lines, csDone: true);
    _fx(perfect ? 'win' : 'end', 300);
    _render();
  }

  void csNext() {
    final all = [
      for (final ch in cs.data!.chapters)
        for (final ls in ch.lessons)
          for (final l in ls.lines) (ch, ls, l),
    ];
    final (ch, ls, l) = all[(all.indexWhere((x) => x.$3 == cs.line) + 1) % all.length];
    csOpen(ch, ls, l);
  }

  void csReviewDue() {
    final due = csDue;
    if (due.isEmpty) return;
    // vừa sai biến nào thì để biến đó xuống cuối, ôn biến khác trước
    final pick = due.where((x) => x.id != cs.line?.id || x.side != cs.side).firstOrNull ?? due.first;
    cs.side = pick.side;
    store.set('csSide', cs.side);
    final (ch, ls, l) = _csFind(pick.id)!;
    csOpen(ch, ls, l);
    csStart();
  }

  void csSetSide(int s) {
    cs.side = s;
    store.set('csSide', s);
    userSide = s;
    cs.drill = null;
    csGoto(cs.ply);
  }

  void csSetNote(String id, String v) {
    if (v.trim().isEmpty) {
      cs.notes.remove(id);
    } else {
      cs.notes[id] = v;
    }
    store.set('courseNote', cs.notes);
  }
}

// ---------- Phòng phân tích ----------
extension AnalysisX on GameController {
  Pos _anStart() => an.fen != null ? Pos.fromFen(an.fen!) : Pos.start();

  void _anLine() {
    an.line = [];
    var n = an.root!;
    while (n.kids.isNotEmpty) {
      n = n.kids[n.sel];
      an.line.add(n);
    }
  }

  List<dynamic> _anPack(MoveNode n) => [n.m, n.sel, [for (final k in n.kids) _anPack(k)]];
  MoveNode _anUnpack(List<dynamic> a, Pos p) {
    final n = MoveNode(a[0] as int);
    for (final k in a[2] as List) {
      final m = (k as List)[0] as int;
      if (!p.isLegal(m)) throw StateError('bad');
      n.kids.add(_anUnpack(k, p.clone()..make(m)));
    }
    final s = a[1] as int;
    n.sel = s >= 0 && s < n.kids.length ? s : 0;
    return n;
  }

  void _anLoad(String? fen, List<int> moves, int ply) {
    an.fen = fen;
    an.root = MoveNode(0);
    var n = an.root!;
    for (final m in moves) {
      final k = MoveNode(m);
      n.kids.add(k);
      n = k;
    }
    an.setup = null;
    _anLine();
    an.ply = ply;
  }

  void _anEnter() {
    userSide = RED;
    an.setup = null;
    final pend = an.pending;
    if (pend != null) {
      an.pending = null;
      _anLoad(pend.fen, pend.moves, pend.ply);
    } else if (an.root == null) {
      try {
        final g = store.get<Map<String, dynamic>?>('analysis', null);
        final fen = g?['fen'] as String?;
        if (fen != null && checkSetup(fen) != null) throw StateError('bad');
        an.fen = fen;
        an.root = g == null ? MoveNode(0) : _anUnpack(g['tree'] as List, _anStart());
        _anLine();
        an.ply = ((g?['ply'] as num?)?.toInt() ?? 0).clamp(0, an.line.length);
      } catch (_) {
        _anLoad(null, [], 0);
      }
    }
    anGoto(an.ply);
  }

  void anGoto(int ply) {
    ply = ply.clamp(0, an.line.length);
    final fwd = ply == an.ply + 1;
    an.ply = ply;
    _setLine(_anStart(), [for (final n in an.line) n.m], ply, forward: fwd);
    state = 'user';
    an.res = null;
    store.set('analysis', {'fen': an.fen, 'tree': _anPack(an.root!), 'ply': an.ply});
    _anShow();
    _anRun();
  }

  void anMove(int m) {
    if (an.setup != null || an.ply >= 600 || !pos.isLegal(m)) return;
    final n = an.at;
    var i = n.kids.indexWhere((k) => k.m == m);
    if (i < 0) {
      n.kids.add(MoveNode(m));
      i = n.kids.length - 1;
    }
    n.sel = i;
    _anLine();
    anGoto(an.ply + 1);
  }

  void _anShow() {
    final end = endScore(pos), over = end != null, chk = pos.inCheck(pos.side);
    coach = Coach(
      over
          ? (chk ? 'Chiếu bí' : (end != 0 ? 'Hết nước đi' : 'Hòa'))
          : '${chk ? game.checkWord : ''}Đến lượt ${sideName(pos.side)}',
      lines: [
        if (over) end != 0 ? '${sideName(-pos.side)} thắng.' : 'Ván hòa.' else if (pos.repCount() >= 3) 'Thế cờ này đã lặp lại 3 lần.',
        if (hist.isNotEmpty) ...[
          'Vừa đi: ${hist.last.name}.',
          for (final x in explain(hist.last.before, hist.last.m)) '• $x',
        ] else
          'Đi quân cho cả hai bên trên bàn cờ. Đi nước khác ở giữa ván sẽ tạo nhánh mới, nhánh cũ vẫn được giữ.',
      ],
    );
    _render();
  }

  void _anRun() {
    an.timer?.cancel();
    if (!an.on || an.setup != null || endScore(pos) != null) return;
    final key = '${pos.toFen()}|${an.ms}', hit = an.cache[key];
    if (hit != null) return _anResult(hit.$1, hit.$2);
    final t = tok;
    // chờ một nhịp: tua nhanh qua nhiều nước thì không gửi yêu cầu cho từng nước
    an.timer = Timer(const Duration(milliseconds: 300), () async {
      if (t != tok || mode != Mode.analysis) return;
      engine.reset();
      final r = await engine.analyse(pos.clone(), SearchOpts(timeMs: an.ms, multipv: 3));
      if (t != tok || mode != Mode.analysis || r == null || !an.on) return;
      final remote = engine.remoteUsed ?? false;
      an.cache[key] = (r, remote);
      if (an.cache.length > 400) an.cache.remove(an.cache.keys.first);
      _anResult(r, remote);
    });
  }

  void _anResult(SearchResult r, bool remote) {
    an.res = r;
    an.resRemote = remote;
    arrows = [for (var i = 0; i < r.multi.length && i < 3; i++) Arrow(r.multi[i].move, i == 0 ? 'best' : 'alt')];
    _render();
  }

  /// Điểm theo phía Đỏ
  String anScore(int s) {
    final r = s * pos.side;
    if (r.abs() > MATE - 500) return '${r > 0 ? game.red : game.black} sát sau ${((MATE - r.abs()) / 2).ceil()}';
    return '${r > 0
        ? '+'
        : r < 0
        ? '−'
        : ''}${(r.abs() / 100).toStringAsFixed(1)}';
  }

  /// Các nước tiếp theo của một phương án (tên nước)
  List<String> anPvNames(PvLine x) {
    final p = pos.clone(), out = <String>[];
    for (final m in x.pv.take(6)) {
      if (!p.isLegal(m)) break;
      out.add(p.moveName(m));
      p.make(m);
    }
    return out;
  }

  void anToggle() {
    an.on = !an.on;
    store.set('anOn', an.on);
    if (!an.on) engine.reset();
    anGoto(an.ply);
  }

  void anSetMs(int ms) {
    an.ms = ms;
    store.set('anMs', ms);
    anGoto(an.ply);
  }

  void anBranch(int i) {
    an.at.sel = i;
    _anLine();
    anGoto(an.ply + 1);
  }

  /// Xoá nước đang xem và mọi nước sau nó (chỉ nhánh này)
  void anCut() {
    if (an.ply == 0) return;
    final cur = an.line[an.ply - 1], par = an.ply > 1 ? an.line[an.ply - 2] : an.root!;
    par.kids.remove(cur);
    par.sel = 0;
    _anLine();
    anGoto(an.ply - 1);
  }

  void anNew() {
    _anLoad(null, [], 0);
    anGoto(0);
  }

  /// Nhập FEN/biên bản; trả về lời báo lỗi hoặc cảnh báo ('' = ổn)
  ({bool ok, String msg}) anImport(String text) {
    final r = parseImport(text);
    final err = r.err ?? (r.fen != null ? checkSetup(r.fen!) : null);
    if (err != null) return (ok: false, msg: err);
    _anLoad(r.fen, r.moves, r.moves.length);
    anGoto(an.ply);
    return (ok: true, msg: r.warn ?? '');
  }

  /// Kỳ phổ của đường đang xem, nhập lại được ở cả app và web
  String anExport() {
    final p = _anStart(), out = StringBuffer('Kỳ phổ ${lc(game.title)}\n');
    if (an.fen != null) out.writeln(game.fenText(an.fen!));
    var row = '', no = 1;
    for (var i = 0; i < an.line.length; i++) {
      final red = p.side == RED;
      if (red || i == 0) row = '$no. ${red ? '' : '... '}';
      row += '${p.moveKey(an.line[i].m)}   ';
      p.make(an.line[i].m);
      if (!red || i == an.line.length - 1) {
        out.writeln(row.trim());
        no++;
      }
    }
    return out.toString();
  }

  /// Đang có ván đấu với máy (sẽ bị thay nếu đánh tiếp từ thế này)
  bool get savedGameInProgress => (store.get<Map<String, dynamic>?>('game', null)?['moves'] as List?)?.isNotEmpty ?? false;

  Future<void> anPlay() => playFrom(
    fen: an.fen,
    moves: [for (final h in hist) h.m],
    side: pos.side,
    title: 'Từ phòng phân tích',
    lines: ['Bạn cầm ${sideName(pos.side)} và đi trước. Máy đánh theo cấp độ đã chọn.'],
  );

  // xếp thế cờ
  void setupBegin() {
    autoStop();
    tok++;
    engine.reset();
    an.timer?.cancel();
    an.setup = SetupState(pos.clone());
    arrows = [];
    selected = -1;
    _setupShow();
  }

  void _setupTap(int sq) {
    final u = an.setup!, b = u.pos.b, tool = u.tool;
    if (tool == null) {
      if (u.from >= 0) {
        if (sq != u.from) {
          b[sq] = b[u.from];
          b[u.from] = 0;
        }
        u.from = -1;
      } else if (b[sq] != 0) {
        u.from = sq;
      }
    } else {
      // mỗi bên chỉ có một Tướng: đặt chỗ mới thì bỏ chỗ cũ
      if (absT(tool) == K) {
        for (var i = 0; i < b.length; i++) {
          if (b[i] == tool) b[i] = 0;
        }
      }
      b[sq] = b[sq] == tool ? 0 : tool;
    }
    _fx('select');
    _setupShow();
  }

  void setupTool(int v) {
    final u = an.setup!;
    u.tool = u.tool == v ? null : v;
    u.from = -1;
    _setupShow();
  }

  void setupSide() {
    an.setup!.pos.side = -an.setup!.pos.side;
    _setupShow();
  }

  void setupEmpty() {
    final u = an.setup!;
    game.setupEmpty(u.pos.b);
    u.from = -1;
    _setupShow();
  }

  void setupStart() {
    final u = an.setup!;
    u.pos.b.setAll(0, Pos.start().b);
    u.pos.side = RED;
    u.from = -1;
    _setupShow();
  }

  void setupCancel() {
    an.setup = null;
    anGoto(an.ply);
  }

  void setupDone() {
    final fen = an.setup!.fen;
    if (checkSetup(fen) != null) return;
    _anLoad(fen == Pos.start().toFen() ? null : fen, [], 0);
    anGoto(0);
  }

  void _setupShow() {
    final u = an.setup!;
    u.err = checkSetup(u.fen);
    selected = u.from;
    moveSerial++;
    coach = Coach(
      'Xếp thế cờ',
      cls: u.err != null ? 'mistake' : null,
      lines: [
        u.err ?? 'Thế cờ hợp lệ. Bấm "Xong" để phân tích.',
        'Chọn quân trong bảng rồi chạm lên bàn cờ để đặt. Không chọn quân nào: chạm một quân trên bàn rồi chạm chỗ mới để dời.',
      ],
    );
    _render();
  }
}

// ---------- Sao lưu / khôi phục (cùng định dạng file với bản web) ----------
class BackupPlan {
  final Map<String, dynamic> good;
  final List<String> bad;
  final DateTime? saved;
  BackupPlan(this.good, this.bad, this.saved);
  int count(String k) => switch (good[k]) {
    final List l => l.length,
    final Map m => m.length,
    _ => 0,
  };
}

bool _isSide(dynamic v) => v == RED || v == BLACK;
bool _isBool(dynamic v) => v is bool;
bool _isStr(dynamic v) => v is String;
bool _isInt(dynamic v) => v is int;
bool _every(dynamic v, bool Function(dynamic) f) => v is Map<String, dynamic> && v.values.every(f);

/// Mỗi khóa được sao lưu kèm hàm kiểm tra kiểu. Không có mã bí mật và phòng chơi online.
final Map<String, bool Function(dynamic)> backupKeys = {
  'side': _isSide,
  'csSide': _isSide,
  'level': (v) => v is int && v >= 1 && v <= 5,
  'opt': (v) => _every(v, _isBool),
  'gmKey': _isBool,
  'anOn': _isBool,
  'anMs': (v) => const [500, 1000, 2000].contains(v),
  'mode': (v) => v != 'online' && Mode.values.any((m) => m.name == v),
  'pzCol': _isStr,
  'gmCol': _isStr,
  'csLine': _isStr,
  'pzIdx': _isInt,
  'gmGame': _isInt,
  'solved': (v) => v is List && v.every((x) => x is String || x is int),
  'solvedFen': (v) => v is List && v.every(_isStr),
  'review': (v) =>
      v is List &&
      v.length <= GameController._revMax &&
      v.every((x) {
        final c = ReviewCard.fromJson(x as Map<String, dynamic>);
        return checkFen(c.fen) == null && Pos.fromFen(c.fen).isLegal(c.best);
      }),
  'themeStat': (v) => _every(v, (x) => x is List && x.length == 2 && x.every((n) => n is num)),
  'course': (v) => _every(v, (c) => c is Map && ['iv', 'due', 'reps', 'lapses'].every((k) => c[k] is num)),
  'courseNote': (v) => _every(v, _isStr),
  'game': (v) =>
      v is Map<String, dynamic> &&
      _isSide(v['side']) &&
      (v['moves'] as List).every((m) {
        SavedCoach.fromJson(m['coach']);
        return m['m'] is int && m['by'] is String && (m['cls'] == null || cls.containsKey(m['cls']));
      }),
  'analysis': (v) => v is Map && v['tree'] is List,
};

extension BackupX on GameController {
  String backupJson() {
    final data = <String, dynamic>{};
    for (final k in backupKeys.keys) {
      final v = store.get<dynamic>(k, null);
      if (v != null) data[k] = v;
    }
    return jsonEncode({'app': game.backupApp, 'version': 1, 'saved': DateTime.now().toUtc().toIso8601String(), 'data': data});
  }

  /// Đọc file sao lưu; null nếu không phải file của app này
  BackupPlan? readBackup(String text) {
    try {
      final d = jsonDecode(text);
      if (d is! Map || d['app'] != game.backupApp) return null;
      final good = <String, dynamic>{}, bad = <String>[];
      for (final e in (d['data'] as Map<String, dynamic>).entries) {
        var ok = false;
        try {
          ok = backupKeys[e.key]?.call(e.value) ?? false;
        } catch (_) {
          /* sai kiểu */
        }
        if (ok) {
          good[e.key] = e.value;
        } else {
          bad.add(e.key);
        }
      }
      return good.isEmpty ? null : BackupPlan(good, bad, DateTime.tryParse('${d['saved']}'));
    } catch (_) {
      return null;
    }
  }

  Future<void> applyBackup(BackupPlan b) async {
    autoStop();
    an.timer?.cancel();
    tok++;
    engine.reset();
    b.good.forEach(store.set);
    _load();
    cs.line = null;
    an
      ..root = null
      ..setup = null;
    gmCol = null;
    gmGame = null;
    gmGuess = false;
    _updateReviewCount();
    if (_mode == Mode.online) online.close();
    _mode = null;
    final m = store.get<String>('mode', 'play');
    await setMode(Mode.values.firstWhere((x) => x.name == m, orElse: () => Mode.play));
  }
}
