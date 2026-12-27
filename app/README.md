# Cờ Tướng (iOS, Flutter)

Bản iOS native của trang web trong `site/`: đấu với máy có thầy chấm từng nước, học khai cuộc theo biến (lịch ôn, ghi chú), bài tập sát cục, ván đại sư (xem lại và luyện đoán nước), phòng phân tích (3 phương án, nhánh, xếp thế cờ), chơi online. Mất mạng vẫn dùng được, trừ chơi online: khi đó máy dùng engine trong app thay cho Pikafish trên máy chủ.

Sao lưu/khôi phục tiến độ (trong Cài đặt) dùng chung file JSON với bản web.

## Cấu trúc
- `lib/engine/engine.dart`: port 1-1 của `site/js/engine.js` (luật, alpha-beta). Hash Zobrist khớp bản JS từng bit nên dùng chung `book.json`.
- `lib/engine/engine_service.dart`: chạy tìm kiếm trong Isolate (tương đương Web Worker).
- `lib/game/`: luồng các chế độ, phân tích và giải thích nước đi (port từ `site/js/app.js`). `study.dart`: khai cuộc, phòng phân tích, tua ván, sao lưu.
- `lib/ui/`: bàn cờ, các thẻ, chủ đề sáng/tối. iPhone 1 cột, iPad 2 cột.
- `assets/data/`: bản sao `site/data/` + `puzzles/thuc-chien.json` (sinh từ `site/js/puzzles.js`).

Khi dữ liệu web thay đổi, chép lại:
```
cp -R ../site/data/* assets/data/
python3 -c "import json;s=open('../site/js/puzzles.js').read();json.dump(json.loads(s[s.index('['):s.rindex(']')+1]),open('assets/data/puzzles/thuc-chien.json','w'),ensure_ascii=False,separators=(',',':'))"
```

## Chạy
```
flutter test                      # engine khớp bản JS + luồng các chế độ
flutter run                       # simulator hoặc iPhone đang cắm
flutter build ipa --export-options-plist=ios/ExportOptions.plist   # bản phát hành, ký bằng nhóm Hung Vu (4H9349K69X)
```
Lần đầu chạy trên máy thật: mở `ios/Runner.xcworkspace`, Runner → Signing & Capabilities → kiểm tra Team là 4H9349K69X. Bundle ID: `com.chungkk.cotuong`.

Chụp màn hình từng chế độ: `flutter build ios --simulator --dart-define=START_MODE=puzzle` (hoặc `course`, `games`, `analysis`).
