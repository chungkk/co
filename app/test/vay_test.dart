import 'dart:math';
import 'package:co_tuong/lite/vay/engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bàn cờ kiểm chứng viết đơn giản hết mức: loang từng nhóm
class Naive {
  final int n;
  List<int> c;
  int turn = 1;
  Naive(this.n) : c = List.filled(n * n, 0);
  List<int> nb(int s) => [if (s >= n) s - n, if (s < n * (n - 1)) s + n, if (s % n > 0) s - 1, if (s % n < n - 1) s + 1];
  (Set<int>, Set<int>) grp(List<int> c, int s) {
    final g = {s}, l = <int>{}, st = [s];
    while (st.isNotEmpty) {
      for (final y in nb(st.removeLast())) {
        if (c[y] == 0) l.add(y);
        if (c[y] == c[s] && g.add(y)) st.add(y);
      }
    }
    return (g, l);
  }

  List<int>? after(int s) {
    if (c[s] != 0) return null;
    final d = [...c]..[s] = turn;
    for (final y in nb(s)) {
      if (d[y] == 3 - turn) {
        final (g, l) = grp(d, y);
        if (l.isEmpty) {
          for (final x in g) {
            d[x] = 0;
          }
        }
      }
    }
    return grp(d, s).$2.isEmpty ? null : d;
  }
}

void main() {
  test('luật: khớp bàn kiểm chứng qua nhiều ván ngẫu nhiên', () {
    final r = Random(3);
    for (var g = 0; g < 12; g++) {
      final n = g.isEven ? 9 : 5, b = GoBoard(n), v = Naive(n);
      List<int>? before; // để nhận ra cướp
      for (var i = 0; i < n * n * 3; i++) {
        final ok = <int>[];
        for (var s = 0; s < n * n; s++) {
          final d = v.after(s);
          final ko = d != null && before != null && d.join() == before.join();
          expect(b.legal(b.pt(s)), d != null && !ko, reason: 'ván $g nước $i ô $s');
          if (d != null && !ko) ok.add(s);
        }
        if (ok.isEmpty) break;
        final s = ok[r.nextInt(ok.length)];
        final keep = v.c;
        v.c = v.after(s)!;
        v.turn = 3 - v.turn;
        before = keep;
        b.play(b.pt(s));
        expect(b.key, v.c.map((x) => '$x').join());
        expect(b.nEmpty, v.c.where((x) => x == 0).length);
      }
    }
  });

  test('tính điểm, quân chết', () {
    // cột 3 Đen, cột 4 Trắng trên bàn 9×9; một quân Trắng chết trong đất Đen
    final ms = <int>[];
    for (var r = 0; r < 9; r++) {
      ms..add(r * 9 + 2)..add(r * 9 + 3);
    }
    ms..add(8 * 9 + 7)..add(4 * 9);
    final b = goReplay(9, ms);
    expect(goScore(b, {}).black, 9 + 1); // vùng trái thành chung vì có quân Trắng
    final s = goScore(b, {4 * 9, 8 * 9 + 7});
    expect((s.black, s.white), (27, 54));
    final own = goOwnership(GoReq(9, ms, vayKomi, 300, 2000, 1));
    expect(own[4 * 9], greaterThan(0.5)); // máy cũng thấy quân đó chết
    expect(own[8 * 9 + 7], lessThan(-0.2)); // đất rộng, quân lẻ vẫn có lúc sống trong ván thử
  });

  test('máy: bắt quân, tốc độ, thắng máy yếu', () {
    for (final n in [9, 13, 19]) {
      final r = goThink(GoReq(n, const [], vayKomi, 100000, 1000, 1));
      // ignore: avoid_print
      print('$n×$n: ${r.playouts} ván thử/giây');
      expect(r.playouts, greaterThan(100));
    }
    int best(GoRes r) {
      var k = 0;
      for (var i = 0; i < r.visits.length; i++) {
        if (r.visits[i] > r.visits[k]) k = i;
      }
      return k;
    }

    // nhóm Trắng 3 quân ở (4,4..) còn một khí
    final t = [for (final (r, c) in [(3, 3), (4, 3), (3, 4), (4, 4), (3, 5), (4, 5), (5, 3), (0, 0), (5, 4), (0, 8), (5, 5), (8, 0), (4, 2), (8, 8)]) r * 9 + c];
    expect(best(goThink(GoReq(9, t, vayKomi, 3000, 3000, 2))), 4 * 9 + 6);

    var win = 0;
    for (var g = 0; g < 4; g++) {
      final ms = <int>[], strong = g.isEven ? 1 : 2;
      var b = goReplay(9, ms);
      final seen = <String>{};
      while (b.passes < 2 && ms.length < 110) {
        final r = goThink(GoReq(9, ms, vayKomi, b.turn == strong ? 600 : 30, 2000, g * 500 + ms.length));
        final ord = [for (var i = 0; i < 82; i++) i]..sort((x, y) => r.visits[y] - r.visits[x]);
        for (final s in ord) {
          final m = s == 81 ? -1 : s;
          final c = goReplay(9, [...ms, m]);
          if (m >= 0 && !seen.add(c.key)) continue;
          ms.add(m);
          b = c;
          break;
        }
      }
      if ((b.quickArea() > vayKomi) == (strong == 1)) win++;
    }
    expect(win, greaterThanOrEqualTo(3));
  });
}
