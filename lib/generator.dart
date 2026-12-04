import 'dart:math';
import 'clues.dart';
import 'words.dart';

int cellKey(int r, int c) => r * 10 + c;

class PlacedWord {
  final String word;
  final int row, col;
  final bool horizontal;
  const PlacedWord(this.word, this.row, this.col, this.horizontal);

  List<int> get cells => [
        for (var i = 0; i < word.length; i++)
          cellKey(row + (horizontal ? 0 : i), col + (horizontal ? i : 0)),
      ];
}

class Puzzle {
  final String letters;
  final List<PlacedWord> placed;
  final List<String> bonus;
  final int rows, cols;
  final Map<int, String> letterAt;
  Puzzle(this.letters, this.placed, this.bonus, this.rows, this.cols, this.letterAt);
}

Map<String, int> _count(String s) {
  final m = <String, int>{};
  for (final ch in s.split('')) {
    m[ch] = (m[ch] ?? 0) + 1;
  }
  return m;
}

bool _fits(String w, Map<String, int> have) {
  for (final e in _count(w).entries) {
    if ((have[e.key] ?? 0) < e.value) return false;
  }
  return true;
}

List<String> wordsFor(String letters) {
  final have = _count(letters);
  return kDict.where((w) => _fits(w, have)).toList();
}

const int _maxDim = 7;

List<PlacedWord> _attempt(List<String> order, int maxWords, Random rnd) {
  final cells = <int, String>{};
  final dirs = <int, int>{};
  final placed = <PlacedWord>[];
  var minR = 0, maxR = 0, minC = 0, maxC = 0;
  int k(int r, int c) => r * 1000 + c;
  bool empty(int r, int c) => !cells.containsKey(k(r, c));

  bool canPlace(String w, int r, int c, bool h) {
    final dr = h ? 0 : 1, dc = h ? 1 : 0;
    final bit = h ? 1 : 2;
    final endR = r + dr * (w.length - 1), endC = c + dc * (w.length - 1);
    if (max(maxR, endR) - min(minR, r) + 1 > _maxDim) return false;
    if (max(maxC, endC) - min(minC, c) + 1 > _maxDim) return false;
    if (!empty(r - dr, c - dc) || !empty(r + dr * w.length, c + dc * w.length)) {
      return false;
    }
    var cross = 0;
    for (var i = 0; i < w.length; i++) {
      final rr = r + dr * i, cc = c + dc * i;
      final ex = cells[k(rr, cc)];
      if (ex != null) {
        if (ex != w[i]) return false;
        if ((dirs[k(rr, cc)]! & bit) != 0) return false;
        cross++;
      } else if (!empty(rr + dc, cc + dr) || !empty(rr - dc, cc - dr)) {
        return false;
      }
    }
    return cross >= 1 && cross < w.length;
  }

  void put(String w, int r, int c, bool h) {
    final dr = h ? 0 : 1, dc = h ? 1 : 0;
    for (var i = 0; i < w.length; i++) {
      final key = k(r + dr * i, c + dc * i);
      cells[key] = w[i];
      dirs[key] = (dirs[key] ?? 0) | (h ? 1 : 2);
    }
    minR = min(minR, r);
    minC = min(minC, c);
    maxR = max(maxR, r + dr * (w.length - 1));
    maxC = max(maxC, c + dc * (w.length - 1));
    placed.add(PlacedWord(w, r, c, h));
  }

  put(order.first, 0, 0, true);
  for (final w in order.skip(1)) {
    if (placed.length >= maxWords) break;
    final options = <List<Object>>[];
    for (final p in placed) {
      for (var i = 0; i < p.word.length; i++) {
        for (var j = 0; j < w.length; j++) {
          if (p.word[i] != w[j]) continue;
          final h = !p.horizontal;
          final r = p.horizontal ? p.row - j : p.row + i;
          final c = p.horizontal ? p.col + i : p.col - j;
          // الكلمة الجديدة عمودية إن كانت القديمة أفقية والعكس
          if (canPlace(w, r, c, h)) options.add([r, c, h]);
        }
      }
    }
    if (options.isNotEmpty) {
      final o = options[rnd.nextInt(options.length)];
      put(w, o[0] as int, o[1] as int, o[2] as bool);
    }
  }
  return placed;
}

class _Layout {
  final List<PlacedWord> placed;
  final int rows, cols;
  final Map<int, String> letterAt;
  _Layout(this.placed, this.rows, this.cols, this.letterAt);
}

_Layout _finish(List<PlacedWord> best) {
  var minR = 999, minC = 999, maxR = -999, maxC = -999;
  for (final p in best) {
    minR = min(minR, p.row);
    minC = min(minC, p.col);
    maxR = max(maxR, p.row + (p.horizontal ? 0 : p.word.length - 1));
    maxC = max(maxC, p.col + (p.horizontal ? p.word.length - 1 : 0));
  }
  final shifted = [
    for (final p in best)
      PlacedWord(p.word, p.row - minR, p.col - minC, p.horizontal),
  ];
  final letterAt = <int, String>{};
  for (final p in shifted) {
    final cs = p.cells;
    for (var i = 0; i < cs.length; i++) {
      letterAt[cs[i]] = p.word[i];
    }
  }
  return _Layout(shifted, maxR - minR + 1, maxC - minC + 1, letterAt);
}

int _score(List<PlacedWord> placed) {
  var minR = 999, maxR = -999, minC = 999, maxC = -999;
  for (final p in placed) {
    minR = min(minR, p.row);
    minC = min(minC, p.col);
    maxR = max(maxR, p.row + (p.horizontal ? 0 : p.word.length - 1));
    maxC = max(maxC, p.col + (p.horizontal ? p.word.length - 1 : 0));
  }
  return placed.length * 100 - (maxR - minR + 1) * (maxC - minC + 1);
}

Puzzle buildPuzzle(String letters, int seed, int maxWords) {
  final rnd = Random(seed * 7919 + 13);
  final all = wordsFor(letters)..sort((a, b) => b.length.compareTo(a.length));
  final longest = all.where((w) => w.length >= all.first.length - 1).toList();
  List<PlacedWord> best = [];
  var bestScore = -1 << 30;
  for (var t = 0; t < 80; t++) {
    final first = longest[rnd.nextInt(longest.length)];
    final rest = all.where((w) => w != first).toList()..shuffle(rnd);
    final placed = _attempt([first, ...rest], maxWords, rnd);
    final s = _score(placed);
    if (s > bestScore) {
      bestScore = s;
      best = placed;
    }
  }
  final l = _finish(best);
  final used = l.placed.map((p) => p.word).toSet();
  return Puzzle(
    letters,
    l.placed,
    all.where((w) => !used.contains(w)).toList(),
    l.rows,
    l.cols,
    l.letterAt,
  );
}

class ClueStage {
  final List<PlacedWord> placed;
  final Map<String, String> clues;
  final int rows, cols;
  final Map<int, String> letterAt;
  ClueStage(this.placed, this.clues, this.rows, this.cols, this.letterAt);
}

const int _chunk = 10;

ClueStage buildClueStage(int index, int maxWords) {
  final total = kClueData.length;
  final chunks = (total + _chunk - 1) ~/ _chunk;
  final round = index ~/ chunks;
  final ci = index % chunks;
  final shuffled = List<int>.generate(total, (i) => i)
    ..shuffle(Random(round * 131 + 7));
  final mine = shuffled.skip(ci * _chunk).take(_chunk).toList();
  final others = shuffled.where((i) => !mine.contains(i)).toList()
    ..shuffle(Random(index * 17 + 3));
  final cand = [...mine, ...others.take(6)];
  final rnd = Random(index * 4241 + 5);
  List<PlacedWord> best = [];
  var bestScore = -1 << 30;
  for (var t = 0; t < 150; t++) {
    final order = [for (final i in cand) kClueData[i][0]]..shuffle(rnd);
    final placed = _attempt(order, maxWords, rnd);
    final s = _score(placed);
    if (s > bestScore) {
      bestScore = s;
      best = placed;
    }
  }
  final l = _finish(best);
  final clues = <String, String>{
    for (final i in cand) kClueData[i][0]: kClueData[i][1],
  };
  return ClueStage(l.placed, clues, l.rows, l.cols, l.letterAt);
}
