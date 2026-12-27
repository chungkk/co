// Mọi thứ riêng của từng môn cờ quân (chữ, khai cuộc, dữ liệu, ký hiệu). Khung chung (controller, UI) chỉ hỏi [game].
// Giống globalThis.GAME của bản web: site/js/tuong.js, site/js/vua.js.
import '../engine/engine.dart' as engine show rules;
import '../engine/engine.dart' show Pos, Rules, RED;
import 'constants.dart';
import 'notation.dart';
import 'tuong/tuong.dart';
import 'vua/vua.dart';

abstract class GameDef {
  const GameDef();
  Rules get rules;
  String get id => rules.id;
  String get title;

  /// Một câu giới thiệu ở màn chọn môn
  String get about;

  /// Tiền tố khóa lưu trữ và mã trong file sao lưu, giống bản web
  String get prefix;
  String get backupApp;

  /// Thư mục dữ liệu trong app
  String get data;

  /// Tên bên đi trước / đi sau
  String get red;
  String get black;
  String get king;
  String get checkWord;

  /// Số nửa nước tối đa của một ván (0 = không giới hạn)
  int get maxPly;
  String get engineName;
  int get bookGames;

  List<Level?> get levels;
  List<List<String>> get book;
  List<Opening> get openings;
  Map<String, String> get themes;
  String themeName(String t) => t;

  /// Lời giải thích chung cho một nước, và các nước đặc biệt cần nói riêng
  String positional(Pos pos, int m);
  List<String> special(Pos pos, int m) => const [];
  String ecoName(String code, String name);

  /// Tùy chọn hiển thị riêng của môn (lưu trong opt[lookKey])
  String get lookKey;
  bool get lookDefault;

  /// Áp dụng tùy chọn; true = tên nước đi đã đổi, phải dựng lại
  bool applyLook(bool v) => false;

  /// Nước đi trong file dữ liệu: 4 ký tự (đã trừ mã '0')
  int decode(List<int> d);

  /// Có bộ bài "thực chiến" đóng sẵn
  bool get builtinPuzzles;
  String get puzzleDefault;

  // xếp thế cờ
  List<int> get setupPieces;
  String setupFen(List<int> b, int side);
  void setupEmpty(List<int> b);

  /// FEN để chép ra ngoài
  String fenText(String fen) => fen;
  String? checkFen(String fen);
  String? checkSetup(String fen);
  ImportResult parse(String text);

  // chữ trên màn hình
  List<(String, String)> get words => const [];
  String get puzzleTab;
  String get puzzleTitle;
  String get gamesTab;
  String get importHelp;
  String get importHint;
  (String, String) get lookOption;
  String get notationHelp;
  String get credits;
}

const gameDefs = <GameDef>[XqGame(), ChessGame()];
GameDef _game = gameDefs[0];

/// Môn đang chơi
GameDef get game => _game;

/// Đổi môn. Phải bỏ GameController cũ trước rồi tạo cái mới.
void setGame(GameDef g) {
  _game = g;
  engine.rules = g.rules;
}

/// Đổi vài từ cho hợp môn cờ (cờ vua: "đại sư" → "kiện tướng")
String say(String s) {
  for (final (a, b) in game.words) {
    s = s.replaceAll(a, b);
  }
  return s;
}

String sideName(int s) => s == RED ? game.red : game.black;
