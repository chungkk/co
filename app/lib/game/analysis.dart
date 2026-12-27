// Tiện ích phân tích và giải thích nước đi bằng lời (port từ app.js).
import 'dart:math' as math;

import '../engine/engine.dart';
import 'game_def.dart';

int sgn(int p) => p > 0 ? 1 : -1;
int absT(int p) => p > 0 ? p : -p;
int pval(int p) => absT(p) == K ? 10000 : rules.val[absT(p)];
String nameOf(int p) => rules.pieceName[absT(p)];
int rowOf(int sq) => sq ~/ rules.cols;
int colOf(int sq) => sq % rules.cols;
int relRow(int sq, int s) => s > 0 ? rowOf(sq) : rules.rows - 1 - rowOf(sq);
int clampS(int s) => s.clamp(-2500, 2500);
String lc(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

/// Ván đã kết thúc ở thế này: điểm của bên vừa đi (thắng / hòa); null = chưa hết. Lặp lại thế cờ không tính.
int? endScore(Pos pos) {
  final o = pos.outcome();
  if (o == null || o.reason == 'repetition') return null;
  return o.winner == 0 ? 0 : (o.winner == -pos.side ? MATE - 1 : 1 - MATE);
}

bool isMate(Pos pos) => endScore(pos) == MATE - 1;

/// Các quân của [side] có thể ăn ô [sq] (bỏ qua ghim)
List<int> attackers(Pos pos, int sq, int side) {
  final b = pos.b, saved = b[sq];
  b[sq] = -side * rules.pawn; // đặt tạm quân đối phương để sinh nước ăn
  final out = <int>[];
  for (final m in pos.gen(true, side)) {
    if (moveTo(m) == sq && !out.contains(m & 127)) out.add(m & 127);
  }
  b[sq] = saved;
  return out;
}

bool isHanging(Pos pos, int sq) {
  final p = pos.b[sq];
  if (p == 0 || absT(p) == K) return false;
  final s = sgn(p), att = attackers(pos, sq, -s);
  if (att.isEmpty) return false;
  final def = attackers(pos, sq, s);
  if (def.isEmpty) return true;
  final minAtt = att.map((f) => pval(pos.b[f])).reduce(math.min);
  return minAtt < pval(p);
}

List<int> hangingSet(Pos pos, int side) {
  final out = <int>[];
  for (var sq = 0; sq < rules.cells; sq++) {
    final p = pos.b[sq];
    if (p != 0 && sgn(p) == side && isHanging(pos, sq)) out.add(sq);
  }
  return out;
}

String listNames(Pos pos, List<int> sqs) {
  final ns = sqs.map((s) => nameOf(pos.b[s])).toList();
  return ns.length <= 1 ? ns.join('') : '${ns.sublist(0, ns.length - 1).join(', ')} và ${ns.last}';
}

String fmtScore(int s) {
  if (s > MATE - 500) return 'Chiếu bí sau ${((MATE - s) / 2).ceil()} nước';
  if (s < -MATE + 500) return 'Bị chiếu bí sau ${((MATE + s) / 2).ceil()} nước';
  final v = s / 100;
  return '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)}';
}

String pct(double x) => '${(x * 100).round()}%';

String fmtInt(int n) {
  final s = n.toString();
  final sb = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) sb.write('.');
    sb.write(s[i]);
  }
  return sb.toString();
}

/// Giải thích một nước đi bằng lời
List<String> explain(Pos pos, int m, {int? score, bool short = false}) {
  final out = <String>[];
  final f = m & 127, t = moveTo(m), p = pos.b[f], q = pos.captured(m), me = sgn(p);
  final after = pos.clone()..make(m);
  final end = endScore(after);
  final check = after.inCheck(after.side);
  if (end != null) return [end != 0 ? 'Chiếu bí, kết thúc ván cờ!' : 'Ván kết thúc hòa.'];
  out.addAll(game.special(pos, m));
  if (score != null && score > MATE - 500) {
    out.add('Có đường chiếu bí: thắng sau ${((MATE - score) / 2).ceil()} nước nếu đi chính xác.');
  }
  if (q != 0) {
    final recap = attackers(after, t, -me).isNotEmpty;
    if (!recap) {
      out.add('Ăn ${nameOf(q)} không mất gì: đối phương không ăn lại được.');
    } else if (pval(q) > pval(p)) {
      out.add('Ăn ${nameOf(q)} bằng ${nameOf(p)}, lời quân dù bị ăn lại.');
    } else if (pval(q) == pval(p)) {
      out.add('Đổi ${nameOf(p)} lấy ${nameOf(q)}.');
    } else {
      out.add('Ăn ${nameOf(q)}.');
    }
  }
  if (check) out.add('Chiếu ${game.king}, buộc đối phương phải đỡ.');
  if (short) return out.isNotEmpty ? out : [game.positional(pos, m)];
  final oppBefore = hangingSet(pos, -me), oppAfter = hangingSet(after, -me);
  final newT = oppAfter.where((s) => !oppBefore.contains(s)).toList();
  if (newT.length >= 2) {
    out.add('Bắt đôi: cùng lúc dọa ăn ${listNames(after, newT)}.');
  } else if (newT.length == 1) {
    out.add('Dọa ăn ${nameOf(after.b[newT[0]])}.');
  }
  final myBefore = hangingSet(pos, me), myAfter = hangingSet(after, me);
  if (myBefore.contains(f) && !myAfter.contains(t)) out.add('Đưa ${nameOf(p)} ra khỏi chỗ bị đe dọa.');
  final saved = myBefore.where((s) => s != f && after.b[s] == pos.b[s] && !myAfter.contains(s)).toList();
  if (saved.isNotEmpty) out.add('Bảo vệ ${listNames(pos, saved)} đang bị đe dọa.');
  if (out.length < 2) out.add(game.positional(pos, m));
  return out;
}

/// Thời gian quân trượt trên bàn (ms), tỷ lệ với quãng đường. Dùng chung cho
/// hiệu ứng bàn cờ và thời điểm phát tiếng quân chạm bàn.
int moveAnimMs(int m) {
  final f = m & 127, t = moveTo(m);
  final dr = (rowOf(f) - rowOf(t)).abs(), dc = (colOf(f) - colOf(t)).abs();
  return (190 + 38 * math.sqrt(dr * dr + dc * dc)).clamp(210, 420).round();
}
