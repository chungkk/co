// Nạp dữ liệu đóng gói trong app (assets/data, sao chép từ site/data).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../engine/engine.dart';
import '../game/game_def.dart';

// ---------- Sách khai cuộc đại sư ----------
class BookMove {
  final int m, n, w, d, l;
  final double share;
  final String name;
  BookMove(this.m, this.n, this.w, this.d, this.l, this.share, this.name);
}

class ProBook {
  final int games;
  final Map<String, List<List<int>>> pos;
  final Map<String, String> eco;
  final Map<String, String> names;
  ProBook(this.games, this.pos, this.eco, this.names);

  static Future<ProBook> load() async {
    final s = await rootBundle.loadString('${game.data}book.json');
    return compute(_parseBook, s);
  }

  List<BookMove>? movesFor(Pos p) {
    final e = pos[p.key];
    if (e == null) return null;
    final legal = p.legalMoves();
    final tot = e.fold<int>(0, (s, x) => s + x[1]);
    return [
      for (final x in e)
        if (legal.contains(x[0])) BookMove(x[0], x[1], x[2], x[3], x[4], x[1] / tot, p.moveName(x[0])),
    ];
  }
}

ProBook _parseBook(String s) {
  final d = jsonDecode(s) as Map<String, dynamic>;
  final pos = <String, List<List<int>>>{};
  (d['pos'] as Map<String, dynamic>).forEach((k, v) {
    pos[k] = [for (final x in v as List) (x as List).cast<int>()];
  });
  return ProBook(
    d['games'] as int,
    pos,
    (d['eco'] as Map<String, dynamic>).cast<String, String>(),
    (d['names'] as Map<String, dynamic>).cast<String, String>(),
  );
}

// ---------- Bài tập sát cục ----------
class Puzzle {
  final String fen;
  final int n;
  final List<int> sol;
  final String? theme, name;
  final List<(int, String)> notes;

  /// Chỉ số gốc trong bộ (khi bộ đã lọc bài trùng), dùng làm khóa tiến độ
  final int? k;
  final List<String> themes;

  /// Độ khó (theo Lichess)
  final int? rating;

  /// Bài tìm nước thắng: phải đi đúng lời giải (khác: chiếu bí trong [n] nước)
  final bool win;

  /// Thẻ ôn lỗi sai (chỉ có ở bộ "Ôn lỗi sai của bạn")
  final ReviewCard? rv;
  Puzzle(this.fen, this.n, this.sol, this.theme, this.name, this.notes, [this.k, this.themes = const [], this.rv, this.rating, this.win = false]);

  List<String> get allThemes => themes.isNotEmpty ? themes : [?theme];

  factory Puzzle.fromJson(Map<String, dynamic> j) => Puzzle(
    j['fen'] as String,
    j['n'] as int,
    (j['sol'] as List).cast<int>(),
    j['theme'] as String?,
    j['name'] as String?,
    [for (final x in (j['notes'] as List?) ?? const []) ((x as List)[0] as int, x[1] as String)],
    j['k'] as int?,
    ((j['themes'] as List?) ?? const []).cast<String>(),
    null,
    j['rating'] as int?,
    j['goal'] == 'win',
  );
}

/// Một thế cờ người chơi từng đi sai, ôn lại theo lịch giãn cách.
class ReviewCard {
  final String fen;
  final int added;
  int best, played, loss, reps, lapses, due;
  String bestName, playedName;

  /// Khoảng cách ôn (ngày); 0 = cần ôn lại ngay
  int iv;
  ReviewCard({
    required this.fen,
    required this.added,
    required this.best,
    required this.played,
    required this.bestName,
    required this.playedName,
    required this.loss,
    this.reps = 0,
    this.lapses = 0,
    this.iv = 0,
    required this.due,
  });

  Map<String, dynamic> toJson() => {
    'fen': fen,
    'added': added,
    'best': best,
    'played': played,
    'bestName': bestName,
    'playedName': playedName,
    'loss': loss,
    'reps': reps,
    'lapses': lapses,
    'iv': iv,
    'due': due,
  };

  factory ReviewCard.fromJson(Map<String, dynamic> j) => ReviewCard(
    fen: j['fen'] as String,
    added: (j['added'] as num).toInt(),
    best: j['best'] as int,
    played: j['played'] as int,
    bestName: j['bestName'] as String,
    playedName: j['playedName'] as String,
    loss: (j['loss'] as num).toInt(),
    reps: (j['reps'] as num?)?.toInt() ?? 0,
    lapses: (j['lapses'] as num?)?.toInt() ?? 0,
    iv: (j['iv'] as num?)?.toInt() ?? 0,
    due: (j['due'] as num).toInt(),
  );
}

class PuzzleCollection {
  final String id, title;
  final String? source;
  final List<Puzzle> items;
  final bool review;
  PuzzleCollection(this.id, this.title, this.source, this.items, {this.review = false});
}

class CollectionInfo {
  final String id;
  String title;
  int count;
  CollectionInfo(this.id, this.title, this.count);
}

const reviewColId = 'on-loi';

Future<List<CollectionInfo>> loadPuzzleIndex() async {
  final list = jsonDecode(await rootBundle.loadString('${game.data}puzzles/index.json')) as List;
  return [
    CollectionInfo(reviewColId, 'Ôn lỗi sai của bạn', 0),
    if (game.builtinPuzzles) CollectionInfo('thuc-chien', 'Thực chiến (máy tự đánh)', 70),
    for (final c in list) CollectionInfo(c['id'] as String, c['title'] as String, c['count'] as int),
  ];
}

Future<PuzzleCollection> loadPuzzleCollection(String id) async {
  if (id == 'thuc-chien' && game.builtinPuzzles) {
    final list = jsonDecode(await rootBundle.loadString('${game.data}puzzles/thuc-chien.json')) as List;
    return PuzzleCollection(id, 'Thực chiến (máy tự đánh)', 'Đào từ ván máy tự đánh, engine kiểm chứng', [
      for (final x in list) Puzzle.fromJson(x as Map<String, dynamic>),
    ]);
  }
  final d = jsonDecode(await rootBundle.loadString('${game.data}puzzles/$id.json')) as Map<String, dynamic>;
  return PuzzleCollection(d['id'] as String, d['title'] as String, d['source'] as String?, [
    for (final x in d['items'] as List) Puzzle.fromJson(x as Map<String, dynamic>),
  ]);
}

// ---------- Ván đại sư ----------
class MasterGame {
  final String m;
  final String? r, b, ev, d, eco, t, fen;
  final int? res;
  final List<(int, String)> notes;
  MasterGame(this.m, this.r, this.b, this.ev, this.d, this.eco, this.t, this.fen, this.res, this.notes);

  factory MasterGame.fromJson(Map<String, dynamic> j) => MasterGame(
    j['m'] as String,
    j['r'] as String?,
    j['b'] as String?,
    j['ev'] as String?,
    j['d'] as String?,
    j['eco'] as String?,
    j['t'] as String?,
    j['fen'] as String?,
    j['res'] as int?,
    [for (final x in (j['notes'] as List?) ?? const []) ((x as List)[0] as int, x[1] as String)],
  );

  List<int> decodeMoves() => _decodeMoves(m);
}

class GameCollection {
  final String id, title;
  final List<MasterGame> games;
  GameCollection(this.id, this.title, this.games);
}

Future<List<CollectionInfo>> loadGameIndex() async {
  final list = jsonDecode(await rootBundle.loadString('${game.data}games/index.json')) as List;
  return [for (final c in list) CollectionInfo(c['id'] as String, c['title'] as String, c['count'] as int)];
}

Future<GameCollection> loadGameCollection(String id) async {
  final s = await rootBundle.loadString('${game.data}games/$id.json');
  return compute(_parseGames, s);
}

GameCollection _parseGames(String s) {
  final d = jsonDecode(s) as Map<String, dynamic>;
  return GameCollection(d['id'] as String, d['title'] as String, [
    for (final x in d['games'] as List) MasterGame.fromJson(x as Map<String, dynamic>),
  ]);
}

/// Mỗi nước 4 ký tự, xem [GameDef.decode]
List<int> _decodeMoves(String m) {
  final out = <int>[];
  for (var k = 0; k + 4 <= m.length; k += 4) {
    out.add(game.decode([for (var i = k; i < k + 4; i++) m.codeUnitAt(i) - 48]));
  }
  return out;
}

// ---------- Lộ trình khai cuộc (tools/build-course.js) ----------
class CourseLine {
  final String id;
  final List<int> moves;
  CourseLine(this.id, this.moves);
}

class Lesson {
  final String title;
  final List<CourseLine> lines;
  Lesson(this.title, this.lines);
}

class Chapter {
  final String title;
  final List<Lesson> lessons;
  Chapter(this.title, this.lessons);
  Iterable<CourseLine> get lines => lessons.expand((l) => l.lines);
}

class CourseData {
  final List<Chapter> chapters;
  CourseData(this.chapters);
}

Future<CourseData> loadCourse() async {
  final d = jsonDecode(await rootBundle.loadString('${game.data}course.json')) as Map<String, dynamic>;
  return CourseData([
    for (final c in d['chapters'] as List)
      Chapter(c['title'] as String, [
        for (final l in c['lessons'] as List)
          Lesson(l['title'] as String, [for (final x in l['lines'] as List) CourseLine(x['id'] as String, _decodeMoves(x['m'] as String))]),
      ]),
  ]);
}
