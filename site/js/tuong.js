/* Gói môn cờ tướng cho khung chung js/app.js. Mỗi môn khai báo globalThis.GAME cùng các trường như dưới đây
   (xem README, mục "Thêm môn cờ mới"). */
(function () {
  'use strict';
  const E = globalThis.XQ, { K, A, B, N, R, C, P } = E;
  const X0 = 50, Y0 = 100, CELL = 100, W = 900, H = 1100;
  const sgn = (p) => (p > 0 ? 1 : -1), absT = (p) => (p > 0 ? p : -p);
  const rowOf = (sq) => (sq / 9) | 0, colOf = (sq) => sq % 9;
  const relRow = (sq, s) => (s > 0 ? rowOf(sq) : 9 - rowOf(sq)); // 9 = hàng cuối của mình, 0 = hàng cuối đối phương

  // Sách khai cuộc nhỏ: chuỗi tên nước
  const BOOK = [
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
  const OPENINGS = [
    { seq: ['Pháo 2 bình 5', 'Pháo 8 bình 5'], name: 'Thuận pháo', tip: 'Hai bên cùng Pháo đầu. Tranh nhau ra Xe nhanh, chú ý trung lộ.' },
    { seq: ['Pháo 8 bình 5', 'Pháo 2 bình 5'], name: 'Thuận pháo', tip: 'Hai bên cùng Pháo đầu. Tranh nhau ra Xe nhanh, chú ý trung lộ.' },
    { seq: ['Pháo 2 bình 5', 'Pháo 2 bình 5'], name: 'Nghịch pháo (Liệt pháo)', tip: 'Đen chơi Pháo đầu ngược cánh, thế cờ sắc bén, đối công ngay từ đầu.' },
    { seq: ['Pháo 8 bình 5', 'Pháo 8 bình 5'], name: 'Nghịch pháo (Liệt pháo)', tip: 'Đen chơi Pháo đầu ngược cánh, thế cờ sắc bén, đối công ngay từ đầu.' },
    { seq: ['Pháo 2 bình 5', 'Mã 8 tiến 7', 'Mã 2 tiến 3', 'Mã 2 tiến 3'], name: 'Pháo đầu đối Bình phong mã', tip: 'Đen ra hai Mã bảo vệ Tốt đầu. Đỏ thường ra Xe, tiến Tốt 7 hoặc tấn công trung lộ.' },
    { seq: ['Pháo 8 bình 5', 'Mã 2 tiến 3', 'Mã 8 tiến 7', 'Mã 8 tiến 7'], name: 'Pháo đầu đối Bình phong mã', tip: 'Đen ra hai Mã bảo vệ Tốt đầu. Đỏ thường ra Xe, tiến Tốt và tấn công trung lộ.' },
    { seq: ['Pháo 2 bình 5'], name: 'Pháo đầu (Trung pháo)', tip: 'Khai cuộc tấn công phổ biến nhất: Pháo nhắm vào Tốt đầu và Tướng. Tiếp theo nên ra Mã, ra Xe.' },
    { seq: ['Pháo 8 bình 5'], name: 'Pháo đầu (Trung pháo)', tip: 'Khai cuộc tấn công phổ biến nhất: Pháo nhắm vào Tốt đầu và Tướng. Tiếp theo nên ra Mã, ra Xe.' },
    { seq: ['Tốt 7 tiến 1'], name: 'Tiên nhân chỉ lộ', tip: 'Tiến Tốt 3 hoặc 7 để mở đường cho Mã, thăm dò ý đồ đối phương.' },
    { seq: ['Tốt 3 tiến 1'], name: 'Tiên nhân chỉ lộ', tip: 'Tiến Tốt 3 hoặc 7 để mở đường cho Mã, thăm dò ý đồ đối phương.' },
    { seq: ['Tượng 3 tiến 5'], name: 'Phi tượng cuộc', tip: 'Khai cuộc phòng thủ vững chắc, phản công sau.' },
    { seq: ['Tượng 7 tiến 5'], name: 'Phi tượng cuộc', tip: 'Khai cuộc phòng thủ vững chắc, phản công sau.' },
    { seq: ['Mã 2 tiến 3'], name: 'Khởi mã cuộc', tip: 'Ra Mã trước, linh hoạt chuyển sang nhiều thế trận.' },
    { seq: ['Mã 8 tiến 7'], name: 'Khởi mã cuộc', tip: 'Ra Mã trước, linh hoạt chuyển sang nhiều thế trận.' },
    { seq: ['Pháo 2 bình 4'], name: 'Sĩ giác pháo', tip: 'Pháo đặt ở góc Sĩ, kín đáo, chuẩn bị ra Xe nhanh.' },
    { seq: ['Pháo 8 bình 6'], name: 'Sĩ giác pháo', tip: 'Pháo đặt ở góc Sĩ, kín đáo, chuẩn bị ra Xe nhanh.' },
    { seq: ['Pháo 2 bình 6'], name: 'Quá cung pháo', tip: 'Pháo đi qua cung Tướng sang cánh kia, thế trận vững.' },
    { seq: ['Pháo 8 bình 4'], name: 'Quá cung pháo', tip: 'Pháo đi qua cung Tướng sang cánh kia, thế trận vững.' },
  ];

  const HAN = { 1: ['帥', '將'], 2: ['仕', '士'], 3: ['相', '象'], 4: ['傌', '馬'], 5: ['俥', '車'], 6: ['炮', '砲'], 7: ['兵', '卒'] };
  const VIET = { 1: 'Tg', 2: 'S', 3: 'T', 4: 'M', 5: 'X', 6: 'P', 7: 'B' };

  const THEME_INFO = {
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

  function positional(pos, m) {
    const f = m & 127, t = m >> 7, p = pos.b[f], me = sgn(p), tp = absT(p);
    const fr = relRow(f, me), tr = relRow(t, me), tc = colOf(t);
    const ownPawnOnFile = () => { for (let r = 0; r < 10; r++) if (pos.b[r * 9 + tc] === me * P) return true; return false; };
    switch (tp) {
      case R:
        if (fr === 9 && (colOf(f) === 0 || colOf(f) === 8)) return 'Ra Xe sớm: Xe mạnh nhất bàn cờ, đừng để Xe nằm im ở góc.';
        if (tr <= 4 && fr > 4) return 'Xe qua sông, uy hiếp hậu phương đối phương.';
        if (!ownPawnOnFile()) return 'Đưa Xe vào đường mở để kiểm soát cả cột.';
        return 'Đưa Xe tới vị trí hoạt động hơn.';
      case N:
        if (fr === 9) return 'Phát triển Mã ra trận, đồng thời bảo vệ Tốt.';
        if (tr <= 4) return 'Mã tiến sang phía đối phương, chuẩn bị tấn công.';
        return 'Điều Mã tới vị trí tốt hơn (chú ý đừng để bị cản chân mã).';
      case C:
        if (tc === 4 && colOf(f) !== 4) return 'Pháo đầu: nhắm thẳng vào trung lộ và Tướng đối phương.';
        return 'Đưa Pháo tới vị trí hoạt động hơn, tìm "ngòi" để tấn công.';
      case P:
        if (tr === 4 && fr === 5) return 'Tốt qua sông: từ giờ được đi ngang, trở thành mối đe dọa.';
        if (fr >= 5 && (tc === 2 || tc === 6)) return 'Tiến Tốt mở đường cho Mã.';
        return 'Tiến Tốt, tăng sức ép.';
      case A: case B: return 'Củng cố phòng thủ quanh Tướng.';
      case K: return 'Đưa Tướng tránh khỏi đường bị tấn công.';
    }
    return 'Cải thiện thế cờ.';
  }
  function grid() {
    const g = [];
    const L = (x1, y1, x2, y2) => g.push(`<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}"/>`);
    for (let r = 0; r < 10; r++) L(X0, Y0 + r * CELL, X0 + 8 * CELL, Y0 + r * CELL);
    for (let c = 0; c < 9; c++) {
      if (c === 0 || c === 8) L(X0 + c * CELL, Y0, X0 + c * CELL, Y0 + 9 * CELL);
      else { L(X0 + c * CELL, Y0, X0 + c * CELL, Y0 + 4 * CELL); L(X0 + c * CELL, Y0 + 5 * CELL, X0 + c * CELL, Y0 + 9 * CELL); }
    }
    L(X0 + 3 * CELL, Y0, X0 + 5 * CELL, Y0 + 2 * CELL); L(X0 + 5 * CELL, Y0, X0 + 3 * CELL, Y0 + 2 * CELL);
    L(X0 + 3 * CELL, Y0 + 7 * CELL, X0 + 5 * CELL, Y0 + 9 * CELL); L(X0 + 5 * CELL, Y0 + 7 * CELL, X0 + 3 * CELL, Y0 + 9 * CELL);
    const mark = (r, c) => {
      const x = X0 + c * CELL, y = Y0 + r * CELL, d = 8, l = 18;
      for (const sx of [-1, 1]) {
        if ((c === 0 && sx < 0) || (c === 8 && sx > 0)) continue;
        for (const sy of [-1, 1]) g.push(`<polyline points="${x + sx * (d + l)},${y + sy * d} ${x + sx * d},${y + sy * d} ${x + sx * d},${y + sy * (d + l)}"/>`);
      }
    };
    for (const [r, c] of [[2, 1], [2, 7], [7, 1], [7, 7]]) mark(r, c);
    for (const r of [3, 6]) for (const c of [0, 2, 4, 6, 8]) mark(r, c);
    g.push(`<rect class="frame" x="${X0 - 12}" y="${Y0 - 12}" width="${8 * CELL + 24}" height="${9 * CELL + 24}"/>`);
    // số cột: mỗi bên đếm từ phải sang trái theo góc nhìn của mình
    const nums = [];
    for (let c = 0; c < 9; c++) {
      const x = X0 + c * CELL;
      nums.push(`<text class="num" x="${x}" y="40">${c + 1}</text>`);
      nums.push(`<text class="num" x="${x}" y="${H - 40}">${9 - c}</text>`);
    }
    return `<g class="lines">${g.join('')}</g>` +
      `<text class="river" x="${X0 + 2 * CELL}" y="${Y0 + 4.5 * CELL}">楚 河</text>` +
      `<text class="river" x="${X0 + 6 * CELL}" y="${Y0 + 4.5 * CELL}">漢 界</text>` + nums.join('');
  }

  globalThis.GAME = {
    id: 'tuong', app: 'cotuong', prefix: 'cotuong.', data: 'data/', E, Notation: globalThis.Notation,
    title: 'Cờ Tướng', pageTitle: 'Cờ Tướng: luyện cùng máy', logo: '帥',
    modes: ['play', 'course', 'puzzle', 'games', 'analysis', 'online'],
    rows: 10, cols: 9, geom: { X0, Y0, CELL, W, H, last: 'rect' }, grid,
    sideNames: { 1: 'Đỏ', '-1': 'Đen' }, sideOption: { 1: 'Đỏ (đi trước)', '-1': 'Đen' },
    king: 'Tướng', checkWord: 'Chiếu tướng! ', maxPly: 300,
    engineName: 'Pikafish', remoteScale: 1.2,
    levels: [
      null,
      { name: 'Mới tập', opts: { depth: 1, multipv: 8 }, margin: 160, randomChance: 0.25 },
      { name: 'Dễ', opts: { depth: 2, multipv: 6 }, margin: 70, randomChance: 0.08 },
      { name: 'Trung bình', opts: { depth: 4, timeMs: 500, multipv: 3 }, margin: 25 },
      { name: 'Khá', opts: { timeMs: 1300, multipv: 2 }, margin: 8 },
      { name: 'Giỏi', opts: { timeMs: 3000, multipv: 1 }, margin: 0 },
    ],
    book: BOOK, openings: OPENINGS, themes: THEME_INFO, positional,
    ecoName: (code, names) => code + ' · ' + (names[code] || ''),
    // tùy chọn hiển thị riêng của môn (lưu trong opt[key])
    optKey: 'han', optDefault: true,
    pieceLabel: (p, opt) => (opt ? HAN[absT(p)][p > 0 ? 0 : 1] : VIET[absT(p)]),
    pieceClass: (p, opt) => (p > 0 ? 'red' : 'black') + (opt ? ' han' : ' viet'),
    // nước đi trong file dữ liệu: "x y x y"
    decode: (s) => ((+s[1]) * 9 + (+s[0])) | (((+s[3]) * 9 + (+s[2])) << 7),
    setupPieces: [K, A, B, N, R, C, P],
    setupPos(b, side) { const p = new E.Pos(); p.b.set(b); p.side = side; return p; },
    setupEmpty(b) { b.fill(0); b[85] = K; b[3] = -K; },
    fenText: (fen) => fen,
    puzzles: { id: 'thuc-chien', title: 'Thực chiến (máy tự đánh)', source: 'Đào từ ván máy tự đánh, engine kiểm chứng', items: globalThis.PUZZLES || [] },
    words: [], // thay chữ khi hiện ra màn hình: [['từ', 'thành'], …]
  };
})();
