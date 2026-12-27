// Cờ vua: chữ, khai cuộc, lời giải thích riêng của môn (port từ site/js/vua.js).
import 'dart:math' as math;

import '../../engine/chess.dart';
import '../../engine/engine.dart';
import '../analysis.dart';
import '../constants.dart';
import '../game_def.dart';
import '../notation.dart';
import 'notation.dart';

const _levels = <Level?>[
  null,
  Level('Mới tập', SearchOpts(depth: 1, multipv: 10), 150, 0.25),
  Level('Dễ', SearchOpts(depth: 2, multipv: 8), 80, 0.08),
  Level('Trung bình', SearchOpts(depth: 4, timeMs: 500, multipv: 4), 30),
  Level('Khá', SearchOpts(timeMs: 1200, multipv: 2), 8),
  Level('Giỏi', SearchOpts(timeMs: 3000, multipv: 1), 0),
];

// Sách khai cuộc nhỏ, dùng khi chưa nạp được book.json (ký hiệu quốc tế)
const _book = [
  ['e4', 'e5', 'Nf3', 'Nc6', 'Bb5', 'a6', 'Ba4', 'Nf6', 'O-O', 'Be7'],
  ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5', 'c3', 'Nf6', 'd3'],
  ['e4', 'e5', 'Nf3', 'Nf6', 'Nxe5', 'd6', 'Nf3', 'Nxe4'],
  ['e4', 'c5', 'Nf3', 'd6', 'd4', 'cxd4', 'Nxd4', 'Nf6', 'Nc3', 'a6'],
  ['e4', 'c5', 'Nf3', 'Nc6', 'd4', 'cxd4', 'Nxd4', 'Nf6', 'Nc3'],
  ['e4', 'e6', 'd4', 'd5', 'Nc3', 'Nf6'],
  ['e4', 'c6', 'd4', 'd5', 'e5', 'Bf5'],
  ['d4', 'd5', 'c4', 'e6', 'Nc3', 'Nf6', 'Bg5', 'Be7'],
  ['d4', 'd5', 'c4', 'c6', 'Nf3', 'Nf6', 'Nc3'],
  ['d4', 'Nf6', 'c4', 'g6', 'Nc3', 'Bg7', 'e4', 'd6'],
  ['d4', 'Nf6', 'c4', 'e6', 'Nc3', 'Bb4'],
  ['d4', 'd5', 'Bf4', 'Nf6', 'e3'],
  ['c4', 'e5', 'Nc3', 'Nf6'],
  ['Nf3', 'd5', 'g3', 'Nf6', 'Bg2'],
];

const _openings = [
  Opening(['e4', 'e5', 'Nf3', 'Nc6', 'Bb5'], 'Khai cuộc Tây Ban Nha (Ruy Lopez)', 'Trắng ép quân Mã đang giữ Tốt e5. Hai bên nhập thành sớm rồi tranh trung tâm bằng c3, d4.'),
  Opening(['e4', 'e5', 'Nf3', 'Nc6', 'Bc4'], 'Khai cuộc Ý', 'Tượng nhắm vào ô f7, điểm yếu nhất của Đen lúc đầu ván. Chú ý các đòn Mg5 và Hậu ra sớm.'),
  Opening(['e4', 'e5', 'Nf3', 'Nc6', 'd4'], 'Khai cuộc Scotland', 'Trắng mở trung tâm ngay, quân cờ ra nhanh và thế cờ thoáng.'),
  Opening(['e4', 'e5', 'Nf3', 'Nf6'], 'Phòng thủ Nga (Petrov)', 'Đen phản công Tốt e4 thay vì giữ e5. Thế cờ cân đối, chắc chắn.'),
  Opening(['e4', 'e5', 'f4'], 'Gambit Vua', 'Trắng thí Tốt f để chiếm trung tâm và mở cột f. Sắc bén, Vua cả hai bên đều dễ bị tấn công.'),
  Opening(['e4', 'c5'], 'Phòng thủ Sicilia', 'Đen đổi Tốt cánh lấy Tốt trung tâm để có thế cờ mất cân bằng. Trắng thường mở bằng Mf3 rồi d4.'),
  Opening(['e4', 'e6'], 'Phòng thủ Pháp', 'Đen dựng chuỗi Tốt e6, d5 chắc chắn. Tượng ô trắng của Đen hay bị kẹt, cần tìm đường ra.'),
  Opening(['e4', 'c6'], 'Phòng thủ Caro-Kann', 'Đen chuẩn bị d5 mà không nhốt Tượng ô trắng. Vững, ít bị tấn công sớm.'),
  Opening(['e4', 'd5'], 'Phòng thủ Scandinavia', 'Đen đánh trung tâm ngay. Hậu ra sớm nên đừng để mất thời gian vì bị đuổi.'),
  Opening(['e4', 'd6'], 'Phòng thủ Pirc', 'Đen nhường trung tâm rồi phản công sau bằng Tượng g7.'),
  Opening(['d4', 'd5', 'c4'], 'Gambit Hậu', 'Trắng dùng Tốt c để kéo Tốt d5 khỏi trung tâm. Đen thường giữ bằng e6 hoặc c6.'),
  Opening(['d4', 'Nf6', 'c4', 'g6'], 'Phòng thủ Ấn Độ cánh Vua / Grünfeld', 'Đen cho Trắng chiếm trung tâm rồi phản công bằng Tượng g7 và e5, c5 hoặc d5.'),
  Opening(['d4', 'Nf6', 'c4', 'e6', 'Nc3', 'Bb4'], 'Phòng thủ Nimzo-Ấn Độ', 'Tượng ghim Mã c3 để kiểm soát ô e4. Có thể đổi Tượng lấy Mã để làm hỏng hàng Tốt của Trắng.'),
  Opening(['d4', 'd5', 'Bf4'], 'Hệ thống London', 'Trắng xây thế chắc với Tốt d4, e3, c3 và Tượng f4. Dễ học, ít phải nhớ biến.'),
  Opening(['d4'], 'Khai cuộc Tốt Hậu', 'Chiếm trung tâm bằng Tốt được Hậu giữ sẵn. Thế cờ thường kín và nặng chiến lược.'),
  Opening(['c4'], 'Khai cuộc Anh', 'Kiểm soát ô d5 từ cánh, linh hoạt chuyển sang nhiều thế trận.'),
  Opening(['Nf3'], 'Khai cuộc Réti', 'Ra Mã trước, chưa lộ ý đồ ở trung tâm.'),
  Opening(['e4', 'e5'], 'Khai cuộc Tốt Vua', 'Hai bên cùng chiếm trung tâm. Tiếp theo nên ra Mã, ra Tượng và nhập thành sớm.'),
  Opening(['e4'], 'Khai cuộc Tốt Vua', 'Chiếm trung tâm, mở đường cho Tượng và Hậu. Đây là nước mở đầu phổ biến nhất.'),
];

/// Tên và lời giải thích các đòn trong bài tập
const _themes = <String, (String, String)>{
  'fork': ('Bắt đôi', 'Một quân cùng lúc tấn công hai mục tiêu. Mã và Hậu hay làm việc này nhất.'),
  'pin': ('Ghim quân', 'Quân bị ghim không dám đi vì phía sau là quân quý hơn hoặc Vua.'),
  'skewer': ('Xiên quân', 'Đánh vào quân quý đứng trước, nó phải tránh và lộ quân phía sau.'),
  'discoveredAttack': ('Đòn mở', 'Một quân đi ra để lộ đường tấn công của quân đứng sau nó.'),
  'doubleCheck': ('Chiếu đôi', 'Hai quân cùng chiếu một lúc: Vua bắt buộc phải chạy.'),
  'deflection': ('Kéo quân phòng thủ đi', 'Buộc quân đang giữ một điểm quan trọng phải rời chỗ.'),
  'attraction': ('Dụ quân vào ô xấu', 'Thí quân để kéo Vua hoặc quân đối phương vào ô bất lợi.'),
  'capturingDefender': ('Ăn quân bảo vệ', 'Bỏ quân đang giữ, mục tiêu phía sau sẽ rơi.'),
  'interference': ('Cắt đường', 'Đặt một quân vào giữa để cắt liên lạc của đối phương.'),
  'clearance': ('Mở đường', 'Dời quân của mình đi để nhường ô hoặc đường cho quân khác.'),
  'intermezzo': ('Nước xen giữa', 'Chưa ăn lại ngay mà chen một nước đe dọa mạnh hơn.'),
  'xRayAttack': ('Tấn công xuyên quân', 'Quân đi xa tác động xuyên qua một quân khác trên cùng đường.'),
  'trappedPiece': ('Bẫy quân', 'Quân đối phương hết ô an toàn để chạy.'),
  'hangingPiece': ('Quân không được giữ', 'Đối phương để hở một quân. Luôn kiểm tra trước khi tính đòn sâu.'),
  'quietMove': ('Nước đi thầm lặng', 'Không chiếu, không ăn, nhưng tạo đe dọa không đỡ được.'),
  'defensiveMove': ('Nước phòng thủ', 'Tìm nước duy nhất giữ được thế cờ.'),
  'sacrifice': ('Thí quân', 'Bỏ quân để đổi lấy đòn quyết định. Phải tính đến cùng mới dám đi.'),
  'exposedKing': ('Vua hở', 'Vua thiếu quân che chắn: tìm các nước chiếu trước tiên.'),
  'kingsideAttack': ('Tấn công cánh Vua', 'Dồn quân vào chỗ Vua đã nhập thành ngắn.'),
  'queensideAttack': ('Tấn công cánh Hậu', 'Dồn quân vào chỗ Vua đã nhập thành dài.'),
  'attackingF2F7': ('Đánh vào f2, f7', 'Lúc đầu ván, ô này chỉ có Vua giữ.'),
  'advancedPawn': ('Tốt tiến sâu', 'Tốt sắp phong cấp mạnh gần bằng một quân lớn.'),
  'promotion': ('Phong cấp', 'Đưa Tốt xuống hàng cuối để đổi thành Hậu.'),
  'underPromotion': ('Phong cấp quân nhỏ', 'Đôi khi Mã hoặc Xe tốt hơn Hậu, ví dụ để tránh hết nước đi.'),
  'enPassant': ('Bắt Tốt qua đường', 'Tốt đối phương vừa đi hai ô, bạn ăn như thể nó chỉ đi một ô.'),
  'zugzwang': ('Hết nước hay', 'Đối phương đi nước nào cũng làm thế cờ xấu đi.'),
  'rookEndgame': ('Tàn cuộc Xe', 'Xe nên đứng sau Tốt thông và hoạt động từ xa.'),
  'pawnEndgame': ('Tàn cuộc Tốt', 'Đếm nước chạy Tốt và giành thế đối Vua.'),
  'queenEndgame': ('Tàn cuộc Hậu', 'Tìm chuỗi chiếu, tránh để đối phương chiếu mãi.'),
  'bishopEndgame': ('Tàn cuộc Tượng', 'Đặt Tốt khác màu ô với Tượng của mình.'),
  'knightEndgame': ('Tàn cuộc Mã', 'Mã chậm: đẩy Tốt biên ra xa nó.'),
  'backRankMate': ('Chiếu bí hàng cuối', 'Vua bị chính hàng Tốt của mình nhốt ở hàng cuối, Xe hoặc Hậu xuống chiếu hết.'),
  'smotheredMate': ('Chiếu bí nghẹt', 'Vua bị quân nhà vây kín, Mã chiếu hết.'),
  'anastasiaMate': ('Chiếu bí Anastasia', 'Mã chặn đường thoát, Xe hoặc Hậu chiếu theo cột biên.'),
  'arabianMate': ('Chiếu bí Ả Rập', 'Xe chiếu sát Vua ở góc, được Mã giữ.'),
  'bodenMate': ('Chiếu bí Boden', 'Hai Tượng bắt chéo nhau chiếu Vua đã nhập thành dài.'),
  'doubleBishopMate': ('Chiếu bí hai Tượng', 'Hai Tượng đứng cạnh nhau quét hai đường chéo.'),
  'dovetailMate': ('Chiếu bí đuôi én', 'Hậu chiếu sát, hai ô thoát chéo bị quân nhà chặn.'),
  'hookMate': ('Chiếu bí móc câu', 'Xe, Mã và Tốt phối hợp giữ lẫn nhau quanh Vua.'),
  'killBoxMate': ('Chiếu bí khung hộp', 'Xe và Hậu nhốt Vua trong khung ba ô.'),
  'vukovicMate': ('Chiếu bí Vuković', 'Xe chiếu sát ở biên, Mã giữ các ô thoát.'),
};

String _positional(Pos pos, int m) {
  final f = moveFrom(m), t = moveTo(m), p = pos.b[f], me = sgn(p);
  final fr = relRow(f, me), tr = relRow(t, me), fc = colOf(f), tc = colOf(t);
  switch (absT(p)) {
    case P:
      if (tr == 1) return 'Tốt còn một bước nữa là phong cấp.';
      var passed = true;
      for (var r = tr - 1; r >= 0 && passed; r--) {
        for (var c = math.max(0, tc - 1); c <= math.min(7, tc + 1); c++) {
          if (pos.b[(me > 0 ? r : 7 - r) * 8 + c] == -me * P) passed = false;
        }
      }
      if (passed && tr <= 4) return 'Đẩy Tốt thông: không còn Tốt nào của đối phương cản được nó.';
      if ((tr == 3 || tr == 4) && (tc == 3 || tc == 4)) return 'Chiếm trung tâm bằng Tốt, mở đường cho các quân phía sau.';
      if (fr == 6 && (tc == 1 || tc == 6) && tr == 5) return 'Chuẩn bị đặt Tượng lên đường chéo dài.';
      if (tr == 5 && tc >= 2 && tc <= 4) return 'Củng cố trung tâm, chuẩn bị ra quân.';
      if (tc == 0 || tc == 7) return tr == 5 ? 'Giành thêm chỗ và ngăn quân đối phương nhảy vào cánh.' : 'Đẩy Tốt biên để giành chỗ ở cánh.';
      return 'Tiến Tốt giành thêm không gian.';
    case N:
      if (fr == 7) {
        return tr == 5 && (tc == 2 || tc == 5) ? 'Phát triển Mã về phía trung tâm, vị trí tự nhiên nhất của nó.' : 'Phát triển Mã ra trận.';
      }
      if (tr <= 3 && tc >= 2 && tc <= 5) return 'Mã chiếm tiền đồn giữa bàn cờ, khống chế nhiều ô.';
      return 'Điều Mã tới vị trí tốt hơn.';
    case B:
      if ((tc == 1 || tc == 6) && tr == 6) return 'Tượng đứng trên đường chéo dài, nhìn thẳng qua trung tâm.';
      if (fr == 7) return 'Phát triển Tượng, dọn đường để nhập thành.';
      return 'Đưa Tượng tới đường chéo thoáng hơn.';
    case R:
      var own = false, opp = false;
      for (var r = 0; r < 8; r++) {
        final x = pos.b[r * 8 + tc];
        if (x == me * P) own = true;
        if (x == -me * P) opp = true;
      }
      if (tr == 1) return 'Xe xuống hàng 7: ép Vua và ăn Tốt từ phía sau.';
      if (!own && fc != tc) return opp ? 'Đưa Xe vào cột nửa mở để ép Tốt đối phương.' : 'Đưa Xe vào cột mở để kiểm soát cả cột.';
      return 'Đưa Xe tới vị trí hoạt động hơn.';
    case Q:
      return fr == 7 && tr >= 5 ? 'Đưa Hậu ra vị trí linh hoạt, nối hai Xe với nhau.' : 'Đưa Hậu tới vị trí hoạt động hơn, chú ý đừng để bị đuổi.';
    case K:
      return pos.b.any((x) => absT(x) == Q) ? 'Đưa Vua tới chỗ an toàn hơn.' : 'Tàn cuộc: Vua là quân chiến đấu, đưa Vua vào trung tâm.';
  }
  return 'Cải thiện thế cờ.';
}

class ChessGame extends GameDef {
  const ChessGame();
  @override
  Rules get rules => allRules[1];
  @override
  String get title => 'Cờ Vua';
  @override
  String get about => '1.727 bài tập, ván kiện tướng, học khai cuộc, chơi online';
  @override
  String get prefix => 'covua.';
  @override
  String get backupApp => 'covua';
  @override
  String get data => 'assets/data/vua/';
  @override
  String get red => 'Trắng';
  @override
  String get black => 'Đen';
  @override
  String get king => 'Vua';
  @override
  String get checkWord => 'Chiếu Vua! ';
  @override
  int get maxPly => 0;
  @override
  String get engineName => 'Stockfish';
  @override
  int get bookGames => 34473;
  @override
  List<Level?> get levels => _levels;
  @override
  List<List<String>> get book => _book;
  @override
  List<Opening> get openings => _openings;
  @override
  Map<String, String> get themes => _info;
  static final _info = {for (final e in _themes.entries) e.key: e.value.$2};
  @override
  String themeName(String t) => _themes[t]?.$1 ?? t;
  @override
  String positional(Pos pos, int m) => _positional(pos, m);
  @override
  List<String> special(Pos pos, int m) {
    final f = moveFrom(m), t = moveTo(m), p = absT(pos.b[f]), pr = m >> 14;
    if (p == K && (t - f).abs() == 2) return ['${t > f ? 'Nhập thành ngắn' : 'Nhập thành dài'}: đưa Vua vào chỗ an toàn và đưa Xe vào trận.'];
    if (pr != 0) return ['Phong cấp thành ${rules.pieceName[pr]}.'];
    if (p == P && (f & 7) != (t & 7) && pos.b[t] == 0) return const ['Bắt Tốt qua đường.'];
    return const [];
  }

  @override
  String ecoName(String code, String name) => name;
  @override
  String get lookKey => 'intl';
  @override
  bool get lookDefault => false;
  @override
  bool applyLook(bool v) {
    final changed = chessIntl != v;
    chessIntl = v;
    return changed;
  }

  /// "x y x y" như cờ tướng; phong cấp thì ký tự cuối là chữ của quân (hàng đến đã biết)
  @override
  int decode(List<int> d) {
    final pr = 'qrbn'.codeUnits.indexOf(d[3] + 48), y = pr < 0 ? d[3] : (d[1] == 1 ? 0 : 7);
    return (d[1] * 8 + d[0]) | ((y * 8 + d[2]) << 7) | (pr < 0 ? 0 : (pr + 2) << 14);
  }

  @override
  bool get builtinPuzzles => false;
  @override
  String get puzzleDefault => 'chieu-bi-1';
  @override
  List<int> get setupPieces => const [K, Q, R, B, N, P];

  /// Thế tự xếp: Vua và Xe còn ở ô ban đầu thì coi như còn quyền nhập thành
  @override
  String setupFen(List<int> b, int side) {
    final p = ChessPos()..b.setAll(0, b);
    p.side = side;
    return ChessPos.fromFen('${p.toFen().split(' ').first} ${side > 0 ? 'w' : 'b'} KQkq -').toFen();
  }

  @override
  void setupEmpty(List<int> b) {
    b.fillRange(0, 64, 0);
    b[60] = K;
    b[4] = -K;
  }

  @override
  String fenText(String fen) => fen.split(' ').length == 4 ? '$fen 0 1' : fen;
  @override
  String? checkFen(String fen) => chessCheckFen(fen);
  @override
  String? checkSetup(String fen) => chessCheckSetup(fen);
  @override
  ImportResult parse(String text) => chessParse(text);

  @override
  List<(String, String)> get words => const [('Đại sư', 'Kiện tướng'), ('đại sư', 'kiện tướng'), ('trung lộ', 'trung tâm')];
  @override
  String get puzzleTab => 'Bài tập';
  @override
  String get puzzleTitle => 'Bài tập chiến thuật';
  @override
  String get gamesTab => 'Ván hay';
  @override
  String get importHelp =>
      'Dán FEN, PGN hoặc biên bản nước đi (1. e4 e5 2. Nf3…, hoặc Mf3 theo chữ Việt). '
      'Sau đó đánh tiếp với máy hoặc bấm "Phân tích ván" để thầy chấm từng nước.';
  @override
  String get importHint => '1. e4 e5 2. Nf3 Nc6\n3. Bb5 a6 …';
  @override
  (String, String) get lookOption => ('Ký hiệu quốc tế K Q R B N', 'Tắt: chữ Việt V H X T M');
  @override
  String get notationHelp =>
      'Ký hiệu nước đi: chữ của quân + ô đến. V là Vua, H là Hậu, X là Xe, T là Tượng, M là Mã, Tốt không ghi chữ. '
      'Dấu x là ăn quân, + là chiếu, # là chiếu bí, 0-0 là nhập thành ngắn, 0-0-0 là nhập thành dài. Ví dụ "Mf3" là Mã đi tới ô f3.';
  @override
  String get credits =>
      'Bài tập và tên khai cuộc: cơ sở dữ liệu mở của Lichess (database.lichess.org, CC0). Ván đấu, thống kê khai cuộc và lộ trình học: '
      'dựng từ các giải đấu Lichess tường thuật, giấy phép CC BY-SA 4.0; phần dữ liệu dựng lại ở đây cũng theo giấy phép đó. '
      'Hình quân cờ: phông Noto Sans Symbols 2 (SIL OFL). Tên khai cuộc được dịch tự động.';
}
