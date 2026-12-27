// Cờ tướng: chữ, khai cuộc, lời giải thích riêng của môn.
import '../../engine/engine.dart';
import '../../engine/xiangqi.dart';
import '../analysis.dart';
import '../constants.dart';
import '../game_def.dart';
import '../notation.dart';
import 'notation.dart';

const _levels = <Level?>[
  null,
  Level('Mới tập', SearchOpts(depth: 1, multipv: 8), 160, 0.25),
  Level('Dễ', SearchOpts(depth: 2, multipv: 6), 70, 0.08),
  Level('Trung bình', SearchOpts(depth: 4, timeMs: 500, multipv: 3), 25),
  Level('Khá', SearchOpts(timeMs: 1300, multipv: 2), 8),
  Level('Giỏi', SearchOpts(timeMs: 3000, multipv: 1), 0),
];

// Sách khai cuộc nhỏ: chuỗi tên nước (dự phòng khi chưa nạp được book.json)
const _book = [
  ['Pháo 2 bình 5', 'Mã 8 tiến 7', 'Mã 2 tiến 3', 'Xe 9 bình 8', 'Xe 1 bình 2', 'Mã 2 tiến 3', 'Tốt 7 tiến 1', 'Tốt 7 tiến 1'],
  ['Pháo 2 bình 5', 'Mã 8 tiến 7', 'Mã 2 tiến 3', 'Mã 2 tiến 3', 'Xe 1 bình 2', 'Xe 9 bình 8'],
  ['Pháo 2 bình 5', 'Pháo 8 bình 5', 'Mã 2 tiến 3', 'Mã 8 tiến 7', 'Xe 1 bình 2', 'Xe 9 bình 8'],
  ['Pháo 2 bình 5', 'Pháo 2 bình 5', 'Mã 2 tiến 3', 'Mã 8 tiến 7', 'Xe 1 bình 2', 'Xe 9 bình 8'],
  ['Pháo 2 bình 5', 'Tượng 3 tiến 5', 'Mã 2 tiến 3', 'Mã 2 tiến 3'],
  ['Pháo 8 bình 5', 'Mã 2 tiến 3', 'Mã 8 tiến 7', 'Mã 8 tiến 7', 'Xe 9 bình 8', 'Xe 9 bình 8'],
  ['Tốt 7 tiến 1', 'Tốt 7 tiến 1', 'Mã 8 tiến 7', 'Mã 8 tiến 7'],
  ['Tốt 7 tiến 1', 'Pháo 2 bình 3', 'Pháo 8 bình 5', 'Tượng 3 tiến 5'],
  ['Tượng 3 tiến 5', 'Pháo 8 bình 4', 'Mã 2 tiến 3', 'Mã 8 tiến 7', 'Xe 1 bình 2', 'Xe 9 bình 8'],
  ['Mã 2 tiến 3', 'Tốt 7 tiến 1', 'Tốt 7 tiến 1', 'Mã 8 tiến 7'],
  ['Pháo 2 bình 4', 'Mã 8 tiến 7', 'Mã 2 tiến 3', 'Xe 9 bình 8'],
];

const _openings = [
  Opening(['Pháo 2 bình 5', 'Pháo 8 bình 5'], 'Thuận pháo', 'Hai bên cùng Pháo đầu. Tranh nhau ra Xe nhanh, chú ý trung lộ.'),
  Opening(['Pháo 8 bình 5', 'Pháo 2 bình 5'], 'Thuận pháo', 'Hai bên cùng Pháo đầu. Tranh nhau ra Xe nhanh, chú ý trung lộ.'),
  Opening(
    ['Pháo 2 bình 5', 'Pháo 2 bình 5'],
    'Nghịch pháo (Liệt pháo)',
    'Đen chơi Pháo đầu ngược cánh, thế cờ sắc bén, đối công ngay từ đầu.',
  ),
  Opening(
    ['Pháo 8 bình 5', 'Pháo 8 bình 5'],
    'Nghịch pháo (Liệt pháo)',
    'Đen chơi Pháo đầu ngược cánh, thế cờ sắc bén, đối công ngay từ đầu.',
  ),
  Opening(
    ['Pháo 2 bình 5', 'Mã 8 tiến 7', 'Mã 2 tiến 3', 'Mã 2 tiến 3'],
    'Pháo đầu đối Bình phong mã',
    'Đen ra hai Mã bảo vệ Tốt đầu. Đỏ thường ra Xe, tiến Tốt 7 hoặc tấn công trung lộ.',
  ),
  Opening(
    ['Pháo 8 bình 5', 'Mã 2 tiến 3', 'Mã 8 tiến 7', 'Mã 8 tiến 7'],
    'Pháo đầu đối Bình phong mã',
    'Đen ra hai Mã bảo vệ Tốt đầu. Đỏ thường ra Xe, tiến Tốt và tấn công trung lộ.',
  ),
  Opening(
    ['Pháo 2 bình 5'],
    'Pháo đầu (Trung pháo)',
    'Khai cuộc tấn công phổ biến nhất: Pháo nhắm vào Tốt đầu và Tướng. Tiếp theo nên ra Mã, ra Xe.',
  ),
  Opening(
    ['Pháo 8 bình 5'],
    'Pháo đầu (Trung pháo)',
    'Khai cuộc tấn công phổ biến nhất: Pháo nhắm vào Tốt đầu và Tướng. Tiếp theo nên ra Mã, ra Xe.',
  ),
  Opening(['Tốt 7 tiến 1'], 'Tiên nhân chỉ lộ', 'Tiến Tốt 3 hoặc 7 để mở đường cho Mã, thăm dò ý đồ đối phương.'),
  Opening(['Tốt 3 tiến 1'], 'Tiên nhân chỉ lộ', 'Tiến Tốt 3 hoặc 7 để mở đường cho Mã, thăm dò ý đồ đối phương.'),
  Opening(['Tượng 3 tiến 5'], 'Phi tượng cuộc', 'Khai cuộc phòng thủ vững chắc, phản công sau.'),
  Opening(['Tượng 7 tiến 5'], 'Phi tượng cuộc', 'Khai cuộc phòng thủ vững chắc, phản công sau.'),
  Opening(['Mã 2 tiến 3'], 'Khởi mã cuộc', 'Ra Mã trước, linh hoạt chuyển sang nhiều thế trận.'),
  Opening(['Mã 8 tiến 7'], 'Khởi mã cuộc', 'Ra Mã trước, linh hoạt chuyển sang nhiều thế trận.'),
  Opening(['Pháo 2 bình 4'], 'Sĩ giác pháo', 'Pháo đặt ở góc Sĩ, kín đáo, chuẩn bị ra Xe nhanh.'),
  Opening(['Pháo 8 bình 6'], 'Sĩ giác pháo', 'Pháo đặt ở góc Sĩ, kín đáo, chuẩn bị ra Xe nhanh.'),
  Opening(['Pháo 2 bình 6'], 'Quá cung pháo', 'Pháo đi qua cung Tướng sang cánh kia, thế trận vững.'),
  Opening(['Pháo 8 bình 4'], 'Quá cung pháo', 'Pháo đi qua cung Tướng sang cánh kia, thế trận vững.'),
];

const han = {
  1: ['帥', '將'],
  2: ['仕', '士'],
  3: ['相', '象'],
  4: ['傌', '馬'],
  5: ['俥', '車'],
  6: ['炮', '砲'],
  7: ['兵', '卒'],
};
const viet = {1: 'Tg', 2: 'S', 3: 'T', 4: 'M', 5: 'X', 6: 'P', 7: 'B'};

const _themes = {
  'Mã hậu pháo': 'Mã đứng trước làm ngòi cho Pháo phía sau, đồng thời khống chế các ô cạnh Tướng. Một trong những đòn sát kinh điển nhất.',
  'Trùng pháo': 'Hai Pháo xếp chồng trên một đường: Pháo trước làm ngòi cho Pháo sau. Tướng chạy dọc đường vẫn bị chiếu.',
  'Bạch diện tướng': 'Lợi dụng luật lộ mặt tướng: Tướng mình khống chế cả cột, Tướng đối phương không thể bước sang.',
  'Pháo đáy': 'Pháo xuống hàng đáy, dùng chính Sĩ/Tượng đối phương làm ngòi, Tướng bị kẹt trong cung.',
  'Song chiếu': 'Một nước tạo ra hai đường chiếu cùng lúc: không thể vừa chặn vừa ăn.',
  'Thí quân': 'Hy sinh quân để mở đường chiếu bí. Phải tính đến cùng mới dám đi!',
  'Xe Mã': 'Xe và Mã phối hợp: Mã khống chế ô thoát, Xe chiếu hết (hoặc ngược lại).',
  'Mã Pháo': 'Mã và Pháo phối hợp vây Tướng.',
  'Tốt sát': 'Tốt qua sông áp sát cung, một Tốt cũng có thể kết liễu ván cờ.',
  'Song xe': 'Hai Xe thay nhau chiếu, dồn Tướng vào đường cùng.',
  'Mã sát': 'Mã chiếu bí: chú ý chân mã và các ô Mã khống chế.',
  'Pháo mượn ngòi': 'Pháo dùng quân của đối phương làm ngòi để chiếu.',
  'Pháo sát': 'Pháo chiếu bí nhờ một quân làm ngòi.',
  'Xe sát': 'Xe chiếu hết: tìm hàng hoặc cột then chốt để Xe chiếm.',
};
String _positional(Pos pos, int m) {
  final f = m & 127, t = m >> 7, p = pos.b[f], me = sgn(p), tp = absT(p);
  final fr = relRow(f, me), tr = relRow(t, me), tc = colOf(t);
  bool ownPawnOnFile() {
    for (var r = 0; r < 10; r++) {
      if (pos.b[r * 9 + tc] == me * P) return true;
    }
    return false;
  }

  switch (tp) {
    case R:
      if (fr == 9 && (colOf(f) == 0 || colOf(f) == 8)) return 'Ra Xe sớm: Xe mạnh nhất bàn cờ, đừng để Xe nằm im ở góc.';
      if (tr <= 4 && fr > 4) return 'Xe qua sông, uy hiếp hậu phương đối phương.';
      if (!ownPawnOnFile()) return 'Đưa Xe vào đường mở để kiểm soát cả cột.';
      return 'Đưa Xe tới vị trí hoạt động hơn.';
    case N:
      if (fr == 9) return 'Phát triển Mã ra trận, đồng thời bảo vệ Tốt.';
      if (tr <= 4) return 'Mã tiến sang phía đối phương, chuẩn bị tấn công.';
      return 'Điều Mã tới vị trí tốt hơn (chú ý đừng để bị cản chân mã).';
    case C:
      if (tc == 4 && colOf(f) != 4) return 'Pháo đầu: nhắm thẳng vào trung lộ và Tướng đối phương.';
      return 'Đưa Pháo tới vị trí hoạt động hơn, tìm "ngòi" để tấn công.';
    case P:
      if (tr == 4 && fr == 5) return 'Tốt qua sông: từ giờ được đi ngang, trở thành mối đe dọa.';
      if (fr >= 5 && (tc == 2 || tc == 6)) return 'Tiến Tốt mở đường cho Mã.';
      return 'Tiến Tốt, tăng sức ép.';
    case A:
    case B:
      return 'Củng cố phòng thủ quanh Tướng.';
    case K:
      return 'Đưa Tướng tránh khỏi đường bị tấn công.';
  }
  return 'Cải thiện thế cờ.';
}

class XqGame extends GameDef {
  const XqGame();
  @override
  Rules get rules => allRules[0];
  @override
  String get title => 'Cờ Tướng';
  @override
  String get about => '875 bài sát cục, 8.785 ván cờ, học khai cuộc, chơi online';
  @override
  String get prefix => 'cotuong.';
  @override
  String get backupApp => 'cotuong';
  @override
  String get data => 'assets/data/';
  @override
  String get red => 'Đỏ';
  @override
  String get black => 'Đen';
  @override
  String get king => 'Tướng';
  @override
  String get checkWord => 'Chiếu tướng! ';
  @override
  int get maxPly => 300;
  @override
  String get engineName => 'Pikafish';
  @override
  int get bookGames => 104186;
  @override
  List<Level?> get levels => _levels;
  @override
  List<List<String>> get book => _book;
  @override
  List<Opening> get openings => _openings;
  @override
  Map<String, String> get themes => _themes;
  @override
  String positional(Pos pos, int m) => _positional(pos, m);
  @override
  String ecoName(String code, String name) => '$code · $name';
  @override
  String get lookKey => 'han';
  @override
  bool get lookDefault => true;
  @override
  int decode(List<int> d) => (d[1] * 9 + d[0]) | ((d[3] * 9 + d[2]) << 7);
  @override
  bool get builtinPuzzles => true;
  @override
  String get puzzleDefault => 'thuc-chien';
  @override
  List<int> get setupPieces => const [K, A, B, N, R, C, P];
  @override
  String setupFen(List<int> b, int side) {
    final p = XqPos()..b.setAll(0, b);
    p.side = side;
    return p.toFen();
  }

  @override
  void setupEmpty(List<int> b) {
    b.fillRange(0, 90, 0);
    b[85] = K;
    b[3] = -K;
  }

  @override
  String? checkFen(String fen) => xqCheckFen(fen);
  @override
  String? checkSetup(String fen) => xqCheckSetup(fen);
  @override
  ImportResult parse(String text) => xqParse(text);

  @override
  String get puzzleTab => 'Sát cục';
  @override
  String get puzzleTitle => 'Bài tập sát cục';
  @override
  String get gamesTab => 'Đại sư';
  @override
  String get importHelp =>
      'Dán FEN, biên bản nước đi (Pháo 2 bình 5…, P2-5…, C2.5…, 炮二平五…) hoặc FEN kèm nước đi. '
      'Sau đó đánh tiếp với máy hoặc bấm "Phân tích ván" để thầy chấm từng nước.';
  @override
  String get importHint => '1. Pháo 2 bình 5  Mã 8 tiến 7\n2. Mã 2 tiến 3  Xe 9 bình 8 …';
  @override
  (String, String) get lookOption => ('Quân cờ chữ Hán', 'Tắt: dùng chữ Việt X, M, P…');
  @override
  String get notationHelp =>
      'Ký hiệu nước đi: Quân · cột · tiến/thoái/bình · số. Cột đánh số 1–9 từ phải sang trái theo phía mỗi bên '
      '(xem số ở mép bàn cờ). Ví dụ "Pháo 2 bình 5" là Pháo ở cột 2 đi ngang sang cột 5.';
  @override
  String get credits =>
      'Dữ liệu ván cờ, cờ thế: kho cộng đồng của vietcotuong.com (nguồn gốc dpxq.com và các sách cờ). '
      'Bộ 68 Sát pháp cơ bản: Jim Png Hau Cheng (xqinenglish.com). Tên ván, tên kỳ thủ được phiên âm Hán-Việt tự động.';
}
