// Dịch tên khai cuộc cờ vua (lichess-org/chess-openings) sang tiếng Việt theo quy tắc.
// "Sicilian Defense: Najdorf Variation, English Attack" → "Phòng thủ Sicilia: biến Najdorf, Tấn công Anh"
const WHOLE = {
  'Ruy Lopez': 'Khai cuộc Tây Ban Nha', 'Italian Game': 'Khai cuộc Ý', 'Scotch Game': 'Khai cuộc Scotland', 'Russian Game': 'Phòng thủ Nga',
  "Queen's Gambit": 'Gambit Hậu', "Queen's Gambit Declined": 'Gambit Hậu từ chối', "Queen's Gambit Accepted": 'Gambit Hậu nhận thí',
  "King's Gambit": 'Gambit Vua', "King's Gambit Accepted": 'Gambit Vua nhận thí', "King's Gambit Declined": 'Gambit Vua từ chối',
  "King's Pawn Game": 'Khai cuộc Tốt Vua', "Queen's Pawn Game": 'Khai cuộc Tốt Hậu', "King's Knight Opening": 'Khai cuộc Mã cánh Vua',
  'Three Knights Opening': 'Khai cuộc Ba Mã', 'Four Knights Game': 'Khai cuộc Bốn Mã', "Bishop's Opening": 'Khai cuộc Tượng', 'Vienna Game': 'Khai cuộc Vienna',
  'Zukertort Opening': 'Khai cuộc Zukertort', 'Indian Defense': 'Phòng thủ Ấn Độ', 'Semi-Slav Defense': 'Phòng thủ bán Slav', 'Slav Defense': 'Phòng thủ Slav',
  'Modern Defense': 'Phòng thủ Hiện đại', 'Main Line': 'biến chính', 'Center Game': 'Khai cuộc trung tâm', 'Giuoco Piano': 'Giuoco Piano (êm)', 'Benko Gambit': 'Gambit Benko', 'Closed': 'thế kín', 'Open': 'thế mở', 'Accepted': 'nhận thí', 'Declined': 'từ chối',
  'Fianchetto': 'Tượng cánh', 'Normal Variation': 'biến thường', 'Exchange Variation': 'biến đổi quân', 'Exchange': 'đổi quân', 'Classical': 'cổ điển', 'Two Knights Defense': 'Phòng thủ Hai Mã',
  'London System': 'Hệ thống London', 'Accelerated London System': 'Hệ thống London sớm', 'Fried Liver Attack': 'Tấn công gan rán (Fried Liver)', "Pirc Defense": 'Phòng thủ Pirc',
};
// phần tên riêng / tính từ đứng trước loại khai cuộc
const WORD = [
  ["Petrov's", 'Petrov'], ["From's", 'From'],  ['Pawn Center', 'trung tâm Tốt'], ['Queen Pawn', 'Tốt Hậu'], ['Double Fianchetto', 'hai Tượng cánh'], ['Double', 'đôi'], ["Queen's Pawn Center", 'trung tâm Tốt Hậu'],
  ["Semi-Slav", 'bán Slav'], ["Semi-Tarrasch", 'bán Tarrasch'], ["Nimzo-Indian", 'Nimzo-Ấn Độ'], ["Bogo-Indian", 'Bogo-Ấn Độ'], ["King's Indian", 'Ấn Độ cánh Vua'], ["Queen's Indian", 'Ấn Độ cánh Hậu'], ["Old Indian", 'Ấn Độ cổ'], ["East Indian", 'Đông Ấn'], ["Black Knights'", 'Mã Đen'],
  ["Hyper-Accelerated", 'siêu tốc'], ["Hyperaccelerated", 'siêu tốc'], ["Accelerated", 'sớm'], ["Queen's Pawn", 'Tốt Hậu'], ["King's Pawn", 'Tốt Vua'], ["Queen's Knight", 'Mã cánh Hậu'], ["King's Knight", 'Mã cánh Vua'], ["Queen's Bishop", 'Tượng cánh Hậu'], ["King's Bishop", 'Tượng cánh Vua'],
  ["Two Knights", 'Hai Mã'], ["Three Knights", 'Ba Mã'], ["Four Knights", 'Bốn Mã'], ["Three Pawns", 'Ba Tốt'], ["Four Pawns", 'Bốn Tốt'], ["Three Pawn", 'Ba Tốt'], ["Isolated Pawn", 'Tốt cô lập'], ["Bishop's", 'Tượng'], ["Queen's", 'Hậu'], ["King's", 'Vua'],
  ['Sicilian', 'Sicilia'], ['French', 'Pháp'], ['English', 'Anh'], ['Italian', 'Ý'], ['Spanish', 'Tây Ban Nha'], ['Russian', 'Nga'], ['Scotch', 'Scotland'], ['Dutch', 'Hà Lan'], ['Polish', 'Ba Lan'], ['Hungarian', 'Hungary'], ['Austrian', 'Áo'], ['American', 'Mỹ'], ['Portuguese', 'Bồ Đào Nha'],
  ['Scandinavian', 'Scandinavia'], ['Catalan', 'Catalan'], ['Indian', 'Ấn Độ'], ['Danish', 'Đan Mạch'], ['Swedish', 'Thụy Điển'], ['Norwegian', 'Na Uy'], ['Ukrainian', 'Ukraina'], ['Czech', 'Séc'], ['Yugoslav', 'Nam Tư'], ['Romanian', 'Romania'], ['Belgrade', 'Belgrade'], ['Canadian', 'Canada'], ['Brazilian', 'Brazil'], ['Chinese', 'Trung Hoa'], ['Icelandic', 'Iceland'], ['Irish', 'Ireland'], ['Wing', 'cánh'],
  ['Neo-Classical', 'tân cổ điển'], ['Semi-Classical', 'bán cổ điển'], ['Classical', 'cổ điển'], ['Modern', 'hiện đại'], ['Symmetrical', 'đối xứng'], ['Orthodox', 'chính thống'], ['Traditional', 'truyền thống'], ['Exchange', 'đổi quân'], ['Advance', 'đẩy Tốt'], ['Closed', 'kín'], ['Open', 'mở'], ['Dragon', 'Rồng'], ['Poisoned Pawn', 'Tốt độc'], ['Positional', 'thế trận'], ['Normal', 'thường'], ['Fianchetto', 'Tượng cánh'], ['Hedgehog', 'Nhím'], ['Center', 'trung tâm'], ['Central', 'trung tâm'], ['Reversed', 'đảo màu'], ['Delayed', 'chậm'], ['Improved', 'cải tiến'], ['Old', 'cổ'], ['Quiet', 'êm'], ['Main', 'chính'],
];
const KIND = [
  [/^(.*?)\s*Countergambit$/, 'Phản gambit'], [/^(.*?)\s*Counterattack$/, 'Phản công'], [/^(.*?)\s*Counter-Gambit$/, 'Phản gambit'], [/^(.*?)\s*Gambit$/, 'Gambit'],
  [/^(.*?)\s*Defen[sc]e$/, 'Phòng thủ'], [/^(.*?)\s*Opening$/, 'Khai cuộc'], [/^(.*?)\s*Game$/, 'Khai cuộc'], [/^(.*?)\s*Attack$/, 'Tấn công'], [/^(.*?)\s*System$/, 'Hệ thống'],
  [/^(.*?)\s*Variation$/, 'biến'], [/^(.*?)\s*Line$/, 'nhánh'], [/^(.*?)\s*Formation$/, 'thế trận'], [/^(.*?)\s*Setup$/, 'thế trận'], [/^(.*?)\s*Trap$/, 'Bẫy'], [/^(.*?)\s*Sacrifice$/, 'đòn thí'], [/^(.*?)\s*Endgame$/, 'tàn cuộc'],
];
const words = (s) => { for (const [a, b] of WORD) s = s.replace(new RegExp('(^|[ -])' + a.replace(/[-']/g, '\\$&') + "(?=$|[ -])", 'g'), (_, x) => x + b); return s; };
function part(s) {
  if (WHOLE[s]) return WHOLE[s];
  const acc = s.match(/^(.*) (Accepted|Declined|Refused|Deferred)$/);
  if (acc) return part(acc[1]) + ({ Accepted: ' nhận thí', Declined: ' từ chối', Refused: ' từ chối', Deferred: ' hoãn' })[acc[2]];
  const wi = s.match(/^with (.*)$/); if (wi) return 'với ' + part(wi[1]);
  for (const [re, vn] of KIND) { const m = s.match(re); if (m) return m[1] ? vn + ' ' + words(m[1]) : vn; }
  return words(s);
}
module.exports = (name) => name.split(': ').map((x) => x.split(', ').map(part).join(', ')).join(': ');
