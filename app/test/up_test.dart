import 'dart:math';
import 'dart:typed_data';
import 'package:co_tuong/lite/up/engine.dart';
import 'package:flutter_test/flutter_test.dart';

UpBoard at(Map<(int, int), (int, bool)> m, int side) {
  final b = Int8List(90), h = Uint8List(90);
  m.forEach((k, v) {
    b[k.$1 * 9 + k.$2] = v.$1;
    h[k.$1 * 9 + k.$2] = v.$2 ? 1 : 0;
  });
  return UpBoard(b, h, side);
}

Set<(int, int)> tos(UpBoard p, int r, int c) => {
  for (final m in p.legal())
    if (mvFrom(m) == r * 9 + c) (mvTo(m) ~/ 9, mvTo(m) % 9),
};

void main() {
  const k = {(9, 4): (1, false), (0, 3): (-1, false)};
  test('nước đi: thế đầu giống cờ tướng, Sĩ Tượng lật rồi đi khắp bàn', () {
    expect(UpBoard.start().legal().length, 44);
    // Sĩ úp chỉ đi trong cung, Sĩ lật ra ngoài được
    expect(tos(at({...k, (9, 3): (2, true)}, 1), 9, 3), {(8, 4)});
    expect(tos(at({...k, (5, 0): (2, false)}, 1), 5, 0), {(4, 1), (6, 1)});
    // Tượng lật qua sông, vẫn bị cản mắt
    expect(tos(at({...k, (5, 2): (3, false)}, 1), 5, 2), {(3, 0), (3, 4), (7, 0), (7, 4)});
    expect(tos(at({...k, (5, 2): (3, false), (4, 1): (-7, false)}, 1), 5, 2), {(3, 4), (7, 0), (7, 4)});
    // Tốt lật ra ở sân nhà chỉ tiến; qua sông đi ngang được
    expect(tos(at({...k, (9, 0): (7, false)}, 1), 9, 0), {(8, 0)});
    expect(tos(at({...k, (4, 0): (7, false)}, 1), 4, 0), {(3, 0), (4, 1)});
    // không được để lộ mặt Tướng
    final p = at({(9, 4): (1, false), (0, 4): (-1, false), (5, 4): (5, false)}, 1);
    expect(tos(p, 5, 4).every((x) => x.$2 == 4), isTrue);
    // quân úp chiếu theo chỗ đứng: Pháo úp ở (2,4)? Mã úp chiếu được
    expect(at({...k, (2, 4): (4, true)}, -1).inCheck(-1), isTrue);
  });

  test('máy ăn quân, thoát chiếu, chiếu bí', () {
    UpRes go(UpBoard p, int lv) => upThink(UpReq(p.b, p.hid, p.side, const [7, 7, 5], const [7, 4, 5], const {}, lv, 7));
    var p = at({...k, (5, 0): (5, false), (5, 6): (-5, false), (9, 0): (5, true)}, 1);
    expect(go(p, 3).move, 45 | (45 + 6) << 7);
    // hai Xe: hết nước đi là thua, kể cả không bị chiếu
    p = at({(9, 4): (1, false), (0, 3): (-1, false), (1, 8): (5, false), (5, 7): (5, false)}, 1);
    final r = go(p, 3);
    p.make(r.move, 0);
    expect(p.legal(), isEmpty);
  });

  test('tự đấu: cấp 3 thắng cấp 1, đúng giờ, mọi nước hợp lệ', () {
    var pts = 0.0;
    for (var g = 0; g < 4; g++) {
      final rnd = Random(g), p = UpBoard.start(), truth = Int8List(90), hi = g.isEven ? 1 : -1;
      for (final sd in [1, -1]) {
        final set = [...upSet]..shuffle(rnd);
        for (var s = 0; s < 90; s++) {
          if (p.hid[s] == 1 && p.b[s] * sd > 0) truth[s] = set.removeLast();
        }
      }
      var n = 0;
      var loser = 0;
      final seen = <String, int>{};
      while (n < 160) {
        final ms = p.legal();
        if (ms.isEmpty) {
          loser = p.side;
          break;
        }
        List<int> pool(int sd) => [for (var s = 0; s < 90; s++) if (p.hid[s] == 1 && p.b[s] * sd > 0) truth[s]];
        final sw = Stopwatch()..start();
        final r = upThink(UpReq(p.b, p.hid, p.side, pool(1), pool(-1), seen, p.side == hi ? 3 : 1, g * 999 + n));
        expect(sw.elapsedMilliseconds, lessThan(2000));
        expect(ms, contains(r.move));
        final t = truth[mvFrom(r.move)];
        truth[mvFrom(r.move)] = 0;
        truth[mvTo(r.move)] = 0;
        p.make(r.move, t);
        seen.update(p.key, (x) => x + 1, ifAbsent: () => 1);
        n++;
      }
      // ignore: avoid_print
      print('ván $g: $n nước, bên thua $loser, cấp 3 cầm $hi');
      pts += loser == 0 ? 0.5 : (loser == hi ? 0 : 1);
    }
    expect(pts, greaterThanOrEqualTo(3));
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('cao thủ: độ sâu', () {
    final p = UpBoard.start();
    final r = upThink(UpReq(p.b, p.hid, 1, upSet, upSet, const {}, 4, 1));
    // ignore: avoid_print
    print('độ sâu ${r.depth}');
    expect(r.depth, greaterThanOrEqualTo(3));
  });
}
