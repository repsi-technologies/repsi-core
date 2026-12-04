/// Exercise search that forgives typos ("bech pres" → Bench Press) and gym shorthand ("db" →
/// dumbbell). Exact and prefix matches rank first, then close spellings.
library;

const _aliases = {
  'db': 'dumbbell',
  'bb': 'barbell',
  'kb': 'kettlebell',
  'ohp': 'overhead press',
  'rdl': 'romanian deadlift',
  'pushup': 'push-ups',
  'pushups': 'push-ups',
  'pullup': 'pull-ups',
  'pullups': 'pull-ups',
  'situp': 'sit-ups',
  'tri': 'tricep',
  'bi': 'bicep',
  'lat': 'lat',
  'chestpress': 'chest press',
};

String _norm(String s) {
  final words = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return words.map((w) => _aliases[w] ?? w).join(' ').replaceAll('-', '');
}

int _distance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// How well one query word matches the best word of a name: 1 exact/prefix, down to 0.
double _wordScore(String q, List<String> words) {
  var best = 0.0;
  for (final w in words) {
    if (w.startsWith(q) || q.startsWith(w) && w.length >= 3) return 1;
    final d = _distance(q, w.length > q.length + 2 ? w.substring(0, q.length + 1) : w);
    final s = 1 - d / (q.length > w.length ? q.length : w.length);
    if (s > best) best = s;
  }
  return best;
}

/// Names matching [query], best first. Typos are tolerated (about one wrong letter in four).
List<String> searchExercises(String query, Iterable<String> names) {
  final q = _norm(query);
  if (q.isEmpty) return names.toList();
  final qWords = q.split(' ');
  final scored = <(String, double)>[];
  for (final name in names.toSet()) {
    final n = _norm(name);
    if (n.contains(q)) {
      scored.add((name, n.startsWith(q) ? 3 : 2));
      continue;
    }
    final words = n.split(' ');
    final s = qWords.map((w) => _wordScore(w, words)).reduce((a, b) => a + b) / qWords.length;
    if (s >= 0.72) scored.add((name, s));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2) != 0 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
  return [for (final e in scored) e.$1];
}

/// A close library name when [query] has no plain match, for "Did you mean …?".
String? didYouMean(String query, Iterable<String> names) {
  final q = _norm(query);
  if (q.length < 3 || names.any((n) => _norm(n).contains(q))) return null;
  final hits = searchExercises(query, names);
  return hits.isEmpty ? null : hits.first;
}
