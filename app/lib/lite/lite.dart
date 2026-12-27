// Khung chung cho các môn gọn (caro, cờ úp, cờ vây): đấu máy hoặc hai người một máy, gợi ý, đi lại, lưu ván, thống kê.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../game/controller.dart' show Store;
import 'worker.dart';

abstract class LiteGame extends ChangeNotifier {
  final Store store;
  final Worker worker = Worker();
  void Function(String)? onFx;
  LiteGame(this.store) {
    vsAi = store.get<bool>('vsAi', true);
    level = store.get<int>('level', 2).clamp(1, 4);
    mySide = store.get<int>('side', 1) < 0 ? -1 : 1;
    sound = store.get<bool>('sound', true);
    twoTap = store.get<bool?>('twoTap', null);
    loadOptions();
  }

  static const levelNames = {1: 'Dễ', 2: 'Vừa', 3: 'Khó', 4: 'Cao thủ'};

  late bool vsAi, sound;
  late int level;

  /// 1 = bên đi trước
  late int mySide;

  /// Bàn nhiều ô: chạm lần hai mới đặt quân. null = tự chọn theo cỡ ô
  bool? twoTap;

  /// Nước đã đi của ván này
  final List<int> moves = [];
  bool thinking = false, hinting = false;

  /// Bên đã xin thua, 0 = không
  int resignedBy = 0;
  bool get resigned => resignedBy != 0;

  /// Thắng: 1 / -1, hòa: 0, chưa xong: null
  int? winner;
  String reason = '';
  bool _counted = false;
  int _gen = 0;
  bool _dead = false;

  /// Nước gợi ý đang hiện
  int? hint;
  String? hintText;

  // ---------- từng môn viết ----------
  void loadOptions() {}
  void clearBoard();

  /// Đi nước [m] (đã chắc là hợp lệ), cập nhật [winner] nếu hết ván. Trả về tên tiếng động
  String apply(int m);

  /// Nước của máy cho bên đang tới lượt; null nếu bị hủy
  Future<int?> think(int level);
  int get turn => moves.length.isEven ? 1 : -1;
  String name(int m);
  String side(int s);

  /// Dữ liệu riêng cần lưu thêm / đọc lại (trước khi đi lại các nước)
  Map<String, dynamic> extra() => const {};
  void setExtra(Map<String, dynamic> m) {}

  /// Bắt đầu ván mới (xáo quân, đổi cỡ bàn…)
  void prepare() {}

  // ---------- chung ----------
  bool get over => winner != null;
  bool get myTurn => !over && (!vsAi || turn == mySide);
  bool get canUndo => !hinting && (vsAi ? moves.length > (mySide > 0 ? 0 : 1) : moves.isNotEmpty);
  bool get canHint => myTurn && !hinting && !waiting;

  /// Đang ở bước đặc biệt (cờ vây: đánh dấu quân chết)
  bool get waiting => false;

  void init() {
    final g = store.get<Map<String, dynamic>>('game', {});
    var ok = false;
    try {
      if (g['moves'] is List) {
        setExtra(g);
        replay((g['moves'] as List).cast<int>());
        final by = g['resigned'];
        if (by is int && by != 0) _resign(by, notify: false);
        _counted = g['counted'] == true || over;
        ok = true;
      }
    } catch (_) {
      // ván lưu hỏng: chơi ván mới
    }
    if (!ok) {
      _reset();
      prepare();
      clearBoard();
    }
    _kick();
  }

  void replay(List<int> ms) {
    _reset();
    clearBoard();
    for (final m in ms) {
      apply(m);
      moves.add(m);
      afterApply();
    }
  }

  /// Sau khi nước đã nằm trong [moves] (kiểm tra lặp thế, hết ván…)
  void afterApply() {}

  void _reset() {
    moves.clear();
    winner = null;
    reason = '';
    resignedBy = 0;
    hint = null;
    hintText = null;
  }

  void _stop() {
    _gen++;
    worker.cancel();
    thinking = false;
    hinting = false;
  }

  void render() {
    if (!_dead) notifyListeners();
  }

  void save() => store.set('game', {...extra(), 'moves': moves, 'resigned': resignedBy, 'counted': _counted});

  void newGame() {
    _stop();
    _reset();
    _counted = false;
    prepare();
    clearBoard();
    save();
    _kick();
  }

  void play(int m) {
    if (over || waiting) return;
    if (hinting) _stop();
    _do(m);
    _kick();
  }

  void _do(int m) {
    hint = null;
    hintText = null;
    var fx = apply(m);
    moves.add(m);
    afterApply();
    if (over) {
      _count();
      fx = !vsAi || winner == 0
          ? 'end'
          : winner == mySide
          ? 'win'
          : 'fail';
    }
    if (sound) onFx?.call(fx);
    save();
  }

  void _count() {
    if (_counted || !vsAi) return;
    _counted = true;
    final st = stats;
    st[winner == 0 ? 2 : (winner == mySide ? 0 : 1)]++;
    store.set('stat$level', st);
  }

  /// Hết ván theo cách riêng của môn (cờ vây tính điểm xong)
  void finish(int w, String why) {
    winner = w;
    reason = why;
    _count();
    save();
    if (sound) onFx?.call(!vsAi || w == 0 ? 'end' : (w == mySide ? 'win' : 'fail'));
    render();
  }

  void resign() {
    if (over) return;
    _stop();
    _resign(vsAi ? mySide : turn);
  }

  void _resign(int loser, {bool notify = true}) {
    resignedBy = loser;
    winner = -loser;
    reason = '${side(loser)} xin thua';
    if (!notify) return;
    _count();
    save();
    if (sound) onFx?.call(vsAi && winner == mySide ? 'win' : 'end');
    render();
  }

  /// Thắng, thua, hòa với máy ở cấp hiện tại
  List<int> get stats => store.get<List<dynamic>>('stat$level', [0, 0, 0]).cast<int>().toList();

  /// Máy xin thua: [think] trả về giá trị này
  static const int giveUp = -99;

  Future<void> _kick() async {
    render();
    if (over || waiting || !vsAi || turn == mySide) return;
    final gen = ++_gen, sw = Stopwatch()..start();
    thinking = true;
    render();
    final m = await think(level);
    final wait = 420 - sw.elapsedMilliseconds;
    if (wait > 0) await Future.delayed(Duration(milliseconds: wait));
    if (gen != _gen || _dead) return;
    thinking = false;
    if (m == giveUp) {
      _resign(turn);
    } else if (m != null) {
      _do(m);
    }
    render();
  }

  Future<void> askHint() async {
    if (!canHint) return;
    final gen = ++_gen;
    hinting = true;
    hint = null;
    hintText = null;
    render();
    final m = await think(math.max(3, level));
    if (gen != _gen || _dead) return;
    hinting = false;
    if (m != null) {
      hint = m == giveUp ? null : m;
      hintText = m == giveUp ? 'Thế này khó cứu rồi.' : 'Gợi ý: ${name(m)}';
    }
    render();
  }

  void undo() {
    if (!canUndo) return;
    _stop();
    final ms = [...moves]..removeLast();
    // đấu máy: lùi tới lượt của mình (khi vừa xin thua thì chỉ bỏ việc xin thua)
    if (resigned && (!vsAi || turn == mySide) && moves.isNotEmpty) ms.add(moves.last);
    if (vsAi) {
      while (ms.isNotEmpty && (ms.length.isEven ? 1 : -1) != mySide) {
        ms.removeLast();
      }
    }
    replay(ms);
    save();
    _kick();
  }

  void setOpponent(int lv) {
    _stop();
    vsAi = lv > 0;
    if (lv > 0) level = lv;
    store
      ..set('vsAi', vsAi)
      ..set('level', level);
    _kick();
  }

  void setSide(int s) {
    if (s == mySide) return;
    mySide = s;
    store.set('side', s);
    newGame();
  }

  void setSound(bool v) {
    sound = v;
    store.set('sound', v);
    render();
  }

  void setTwoTap(bool v) {
    twoTap = v;
    store.set('twoTap', v);
    render();
  }

  /// Câu trạng thái dưới bàn cờ
  String get status {
    if (over) {
      if (winner == 0) return 'Hòa. $reason';
      return vsAi ? (winner == mySide ? 'Bạn thắng! $reason' : 'Máy thắng. $reason') : '${side(winner!)} thắng! $reason';
    }
    if (thinking) return 'Máy đang nghĩ…';
    if (hinting) return 'Đang tìm nước hay…';
    return hintText ?? (vsAi ? 'Tới lượt bạn (${side(turn)})' : 'Tới lượt ${side(turn)}');
  }

  @override
  void dispose() {
    _dead = true;
    _stop();
    super.dispose();
  }
}
