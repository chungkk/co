// Đọc thế cờ (FEN) và biên bản nước đi người dùng dán vào, theo môn đang chơi.
import 'game_def.dart';

class ImportResult {
  final String? fen, err, warn, notation;
  final List<int> moves;
  const ImportResult({this.fen, this.moves = const [], this.err, this.warn, this.notation});
}

/// Kiểm tra FEN; trả về lời báo lỗi hoặc null nếu hợp lệ
String? checkFen(String fen) => game.checkFen(fen);

/// Thế cờ người dùng tự xếp: [checkFen] thêm số lượng quân và ô được phép đứng
String? checkSetup(String fen) => game.checkSetup(fen);

/// Đọc văn bản: FEN (tùy chọn) và/hoặc biên bản nước đi
ImportResult parseImport(String text) => game.parse(text);
