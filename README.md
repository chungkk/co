# Cờ: luyện cùng máy

Nhiều môn cờ trong một trang, hiện có cờ tướng và cờ vua. Web tĩnh (HTML/CSS/JS thuần), deploy tại https://co.halle.biz qua Coolify trên `oracle-a1`. App iOS (`app/`) có năm môn: cờ tướng và cờ vua (đủ chức năng như web), cờ úp, caro, cờ vây (đấu máy hoặc hai người một máy, chưa có online).

Khung dùng chung:
- `site/js/boot.js`: màn chọn môn; `?mon=tuong|vua` nạp gói của môn đó. Link mời cũ `?p=MÃ` (không có `mon`) là phòng cờ tướng.
- `site/js/app.js`: giao diện, gợi ý, chấm điểm, bài tập, khai cuộc, phân tích, online. Không chứa gì riêng của một môn, chỉ đọc `globalThis.GAME`.
- `site/js/search.js`: thuật toán tìm nước (alpha-beta); `site/js/worker.js?mon=…`: chạy nó trong Web Worker.

Từng môn:
- Cờ tướng: `engine.js` (luật, sinh nước, đánh giá), `notation.js` (đọc FEN, biên bản Việt/WXF/chữ Hán), `puzzles.js`, `tuong.js` (gói `GAME`), dữ liệu `site/data/`.
- Cờ vua: `vua-engine.js`, `vua-notation.js` (FEN, PGN, ký hiệu quốc tế và Việt), `vua-pieces.js` (hình quân), `vua.js` (gói `GAME`), dữ liệu `site/data/vua/`.

Thêm môn cờ mới (loại đi quân, một nước = ô đi → ô đến):
1. Engine có `Pos` với các hàm như `vua-engine.js`: `start, fromFen, toFen, clone, make, unmake, gen, legalMoves, isLegal, inCheck, repCount, outcome, captured, moveName, moveKey, fromUci, historyPairs, setHistory, h1/h2`. Nước đi: `ô đi | ô đến << 7 | quân phong cấp << 14`.
2. Gói `GAME` theo mẫu `vua.js` (bàn cờ, tên bên, cấp độ, lời giải thích, chữ riêng trong `text`), tiền tố lưu trữ `prefix` riêng để tiến độ các môn không lẫn nhau.
3. Khai báo trong `boot.js`, `worker.js`, `GAMES` của `server/online.js` và `server/engine-server.js`, dòng `COPY` trong `Dockerfile`.

Đổi file trong `site/js` hay `site/css` thì tăng `?v=` ở nơi nạp nó (`index.html`, `boot.js`, `worker.js`).

Chạy thử: `cd site && python3 -m http.server 8765`

## Chơi online (không cần tài khoản)
`server/online.js` (chạy chung tiến trình với `server/engine-server.js`): phòng chơi trong bộ nhớ, máy chủ kiểm tra luật (dùng chung engine với bản web) và đồng hồ. Trường `game` (`tuong`, `vua`) chọn môn; không gửi là cờ tướng (app iOS bản cũ và trang cũ).
- `POST /api/online/quick|new|join|act`, trạng thái qua Server-Sent Events `GET /api/online/events?room=&token=` (nginx tắt đệm cho đường này).
- Mỗi máy tự sinh token bí mật (localStorage / SharedPreferences) để vào lại ván; tên hiển thị tự chọn. Link mời: `https://co.halle.biz/?mon=tuong&p=MÃPHÒNG`.
- Đồng hồ 3+2, 5+3, 10+5, 15+10, 30+0; hết giờ thua. Xin hòa, đầu hàng, ván mới (đổi bên), người thứ ba vào phòng là người xem.
- Phòng nằm trong bộ nhớ: deploy lại thì các ván đang chơi mất.
- Kiểm tra: `node server/test/online.test.js`; app: `ONLINE_TEST_URL=http://127.0.0.1:8081/api/online/ flutter test test/online_test.dart` (khi engine-server đang chạy).

## Máy chấm Pikafish, Stockfish (máy chủ)
Cờ tướng dùng Pikafish, cờ vua dùng [Stockfish](https://github.com/official-stockfish/Stockfish) 19 (GPLv3), mỗi môn một nhóm tiến trình và hàng đợi riêng. Thiếu file Stockfish thì cờ vua tự dùng engine trong trình duyệt.
Thầy chấm nước, gợi ý, phân tích ván, đoán nước đại sư và ôn lỗi gọi `POST /api/analyse` tới
[Pikafish](https://github.com/official-pikafish/Pikafish) chạy trên máy chủ (`server/engine-server.js`, Node không cần thư viện).
Máy chủ lỗi/bận (503) hoặc không có mạng thì tự dùng engine trong trình duyệt/app; máy đối thủ và bài tập sát cục vẫn dùng engine cũ.
- `Dockerfile`: biên dịch Pikafish bản phát hành cố định (kiểm SHA-256 mã nguồn, gói phát hành, `pikafish.nnue`), nginx chuyển `/api/` sang Node (cổng 8080 nội bộ).
- Biến môi trường: `ENGINES` (số tiến trình Pikafish, mặc định 2), `SF_ENGINES` (Stockfish, mặc định 1), `STOCKFISH` (đường dẫn), `HASH_MB` (mặc định 64).
- Điểm Pikafish nhân 1,2 (`REMOTE_SCALE`) để giữ ngưỡng xếp loại nước đi của engine cũ.
- Giấy phép: Pikafish là GPLv3 (chạy trên máy chủ, không phân phối kèm app). File mạng `pikafish.nnue` có giấy phép riêng (`NNUE-License.md`): **không dùng cho mục đích thương mại khi chưa được phép**.
- Chạy thử cục bộ: build Pikafish (`make build ARCH=apple-silicon` trong `src/`, đặt `pikafish.nnue` cùng thư mục) rồi `PIKAFISH=/đường/dẫn/pikafish ENGINE_PORT=8081 node server/engine-server.js`.

## Bài tập sát cục
`tools/`: đào thế cờ từ ván máy tự đánh (`node mine.js <seed> <số ván>`), phân loại đòn (`classify.js`), chọn bộ bài (`select.js` → `site/js/puzzles.js`). Chạy trong thư mục `tools/`.

## Dữ liệu cờ tướng (`site/data/`)
Nguồn: [chasoft/community-xiangqi-games-database](https://github.com/chasoft/community-xiangqi-games-database) (định dạng DhtmlXQ), tải về `data-src/src` (sparse clone: puzzles, end-games, selected-games, tournaments).
- `tools/dhtml.js`: đọc file DhtmlXQ, phát lại và kiểm tra nước đi.
- `tools/hanviet.js`: phiên âm Hán-Việt (tên kỳ thủ, khai cuộc ECCO, tên thế cờ).
- `node build-book.js <data/tournaments>` → `data/book.json`: sách khai cuộc từ ~104k ván giải đấu (24 nửa nước đầu).
- `node build-classics.js <id>` → `data/puzzles/<id>.json`: sát cục cổ phổ/sách sát pháp, engine kiểm chứng.
- `node dedupe-puzzles.js`: bỏ thế cờ trùng trong cùng bộ (bài giữ chỉ số gốc ở trường `k` để tiến độ đã lưu không lệch). Thế cờ có ở nhiều bộ: giải một lần là tính đã giải ở mọi bộ.
- `node build-games.js` → `data/games/`: 46 bộ ván đại sư (~8.8k ván) để xem lại và luyện đoán nước.
- `node tools/build-course.js` → `data/course.json`: lộ trình học khai cuộc (chương → bài ECCO → biến) dựng từ `book.json`. Mã biến tính từ chính các nước đi nên dựng lại không làm lệch tiến độ đã lưu.

## Dữ liệu cờ vua (`site/data/vua/`)
Nguồn: [database.lichess.org](https://database.lichess.org/). Bài tập và tên khai cuộc ([lichess-org/chess-openings](https://github.com/lichess-org/chess-openings)) là CC0; ván đấu các giải tường thuật là **CC BY-SA 4.0**: phải ghi nguồn (chân trang) và dữ liệu dựng từ đó (`book.json`, `course.json`, `games/`) giữ cùng giấy phép.
- `zstd -dc lichess_db_puzzle.csv.zst | node tools/build-vua-puzzles.js` → `puzzles/`: 15 bộ, 1.727 bài. Bản hiện tại lấy từ ~838 nghìn bài đầu file.
- `node tools/build-vua-games.js <thư mục *.pgn.zst> <thư mục chess-openings>` → `book.json`, `games/`: ván giải 10/2025–9/2026, hai bên trung bình Elo ≥ 2400, bỏ ván máy đấu máy. `tools/vua-names.js` dịch tên khai cuộc.
- `node tools/build-vua-course.js` → `course.json`. Chạy sau bước trên.

## Học khai cuộc, phòng phân tích, sao lưu (web)
- Học khai cuộc: thẻ nhớ `cotuong.course` theo `mã biến:r|b` (bên cầm quân), giãn lịch như sổ lỗi sai; đi đúng trọn biến ở hai kỳ ôn khác nhau thì tính là đã thuộc. Luyện từ giữa biến hoặc trước hạn không đẩy lịch.
- Phân tích: cây nước có nhánh (`cotuong.analysis`), 3 phương án từ `/api/analyse`. Thế cờ tự xếp phải qua `Notation.checkSetup`.
- Sao lưu: file JSON gồm các khóa liệt kê trong `BACKUP` (`site/js/app.js`), không có mã bí mật chơi online. Thêm khóa lưu trữ mới thì thêm vào đó kèm hàm kiểm tra kiểu.

## App iOS: thêm môn cờ
- Môn đủ chức năng (sách khai cuộc, bài tập, ván hay, online): luật ở `app/lib/engine/`, phần chữ và dữ liệu là một `GameDef` trong `app/lib/game/<môn>/`, thêm vào `gameDefs`.
- Môn gọn: thư mục `app/lib/lite/<môn>/` gồm `engine.dart` (luật và máy, chạy ở isolate riêng) và một lớp kế thừa `LiteGame`; thêm vào `hubEntries` trong `app/lib/ui/hub.dart`.
- Máy cờ úp chỉ nhận những gì bên đó được phép biết (`UpGame.pool`), không được gửi quân thật dưới quân úp.
- Mở thẳng một môn khi thử: `flutter run --dart-define=START_GAME=vua` (`tuong`, `up`, `caro`, `vay`, `hub`).
