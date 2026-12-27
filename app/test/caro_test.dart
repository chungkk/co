import 'dart:math';
import 'package:co_tuong/lite/caro/engine.dart';
import 'package:flutter_test/flutter_test.dart';

int sq(int r, int c) => r * caroN + c;
CaroBoard put(List<(int, int)> x, List<(int, int)> o, {bool block = false}) {
  final b = CaroBoard(block: block);
  for (final (r, c) in x) {
    b.play(sq(r, c), 1);
  }
  for (final (r, c) in o) {
    b.play(sq(r, c), -1);
  }
  return b;
}

void main() {
  test('năm quân, sáu quân, luật chặn hai đầu, mép bàn', () {
    final five = [for (var i = 3; i < 8; i++) (7, i)];
    expect(put(five, []).fives, greaterThan(0));
    expect(put(five, []).winLine().length, 5);
    expect(put([...five, (7, 8)], []).winLine().length, 6);
    expect(put(five, [(7, 2), (7, 8)]).fives, greaterThan(0));
    expect(put(five, [(7, 2), (7, 8)], block: true).fives, 0);
    expect(put(five, [(7, 2)], block: true).fives, greaterThan(0));
    // sát mép: mép không tính là chặn
    expect(put([for (var i = 0; i < 5; i++) (7, i)], [(7, 5)], block: true).fives, greaterThan(0));
    // chặn đầu thứ hai sau khi đã có năm không còn xảy ra trong ván thật, nhưng đi lại phải khôi phục đúng
    final b = put(five, [(7, 2)], block: true);
    b.play(sq(7, 8), -1);
    expect(b.fives, 0);
    b.undo(sq(7, 8));
    expect(b.fives, greaterThan(0));
  });

  test('điểm cộng dồn khớp tính lại từ đầu sau khi đi và lùi ngẫu nhiên', () {
    final r = Random(1);
    for (final block in [false, true]) {
      final b = CaroBoard(block: block), st = <int>[];
      for (var i = 0; i < 400; i++) {
        if (st.length > 3 && r.nextInt(3) == 0) {
          b.undo(st.removeLast());
        } else {
          final e = [for (var s = 0; s < caroCells; s++) if (b.b[s] == 0) s];
          final m = e[r.nextInt(e.length)];
          b.play(m, st.length.isEven ? 1 : -1);
          st.add(m);
        }
      }
      final f = CaroBoard(block: block);
      for (var i = 0; i < st.length; i++) {
        f.play(st[i], i.isEven ? 1 : -1);
      }
      expect((b.score, b.fives, b.count), (f.score, f.fives, f.count));
    }
  });

  test('máy thắng ngay, chặn bốn, chặn ba hở, tìm chuỗi bốn', () {
    var b = put([(7, 3), (7, 4), (7, 5), (7, 6)], [(6, 3), (6, 4), (6, 5), (6, 6)]);
    expect([sq(7, 2), sq(7, 7)], contains(CaroAi(b, 1000).best(1, 4).move));
    b = put([(7, 3), (7, 4), (7, 5), (7, 6)], [(7, 2), (2, 2), (3, 9)]);
    expect(CaroAi(b, 1000).best(-1, 4).move, sq(7, 7));
    b = put([(7, 5), (7, 6), (7, 7)], [(2, 2), (12, 3)]);
    expect([sq(7, 4), sq(7, 8), sq(7, 3), sq(7, 9)], contains(CaroAi(b, 1500).best(-1, 4).move));
    // hai ba bị chặn một đầu giao nhau ở (7,7): đánh vào đó thành bốn-bốn
    b = put([(7, 4), (7, 5), (7, 6), (4, 7), (5, 7), (6, 7)], [(7, 3), (3, 7), (12, 12), (13, 2), (2, 13)]);
    final m = CaroAi(b, 1500).vcf(1, 6);
    expect(m, greaterThanOrEqualTo(0));
    b.play(m, 1);
    expect(b.fiveSpots(1).length, greaterThanOrEqualTo(1));
  });

  test('cấp cao thắng cấp thấp, nước nào cũng hợp lệ và đúng giờ', () {
    var hi = 0;
    for (var g = 0; g < 4; g++) {
      final ms = <int>[], b = CaroBoard(block: g.isOdd);
      final hiSide = g < 2 ? 1 : -1;
      var side = 1;
      while (b.fives == 0 && ms.length < 120) {
        final sw = Stopwatch()..start();
        final m = caroThink(CaroReq(ms, b.block, side == hiSide ? 3 : 1, g * 1000 + ms.length)).move;
        expect(sw.elapsedMilliseconds, lessThan(2500));
        expect(b.b[m], 0);
        b.play(m, side);
        ms.add(m);
        side = -side;
      }
      if (b.fives * hiSide > 0) hi++;
    }
    expect(hi, 4);
  });

  test('cao thủ: độ sâu', () {
    final r = caroThink(CaroReq([sq(7, 7), sq(6, 7), sq(8, 8), sq(6, 6), sq(6, 8), sq(8, 6)], false, 4, 1));
    // ignore: avoid_print
    print('độ sâu ${r.depth}, điểm ${r.score}, ${caroName(r.move)}');
    expect(r.depth, greaterThanOrEqualTo(4));
  });
}
