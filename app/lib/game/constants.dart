import '../engine/engine.dart';

const int coachMs = 1100;

class Level {
  final String name;
  final SearchOpts opts;
  final int margin;
  final double randomChance;
  const Level(this.name, this.opts, this.margin, [this.randomChance = 0]);
}

class MoveClass {
  final String label, short, icon;
  const MoveClass(this.label, this.short, this.icon);
}

const cls = <String, MoveClass>{
  'best': MoveClass('Nước hay nhất', 'Hay nhất', '★'),
  'good': MoveClass('Nước tốt', 'Tốt', '✓'),
  'book': MoveClass('Nước của đại sư', 'Đại sư', '📖'),
  'inacc': MoveClass('Chưa chính xác', 'Chưa chuẩn', '?!'),
  'mistake': MoveClass('Sai lầm', 'Sai lầm', '?'),
  'blunder': MoveClass('Nước hỏng', 'Hỏng', '??'),
};

const accOf = {'best': 100, 'book': 100, 'good': 90, 'inacc': 65, 'mistake': 35, 'blunder': 5};

class Opening {
  final List<String> seq;
  final String name;
  final String? tip;
  const Opening(this.seq, this.name, this.tip);
}
