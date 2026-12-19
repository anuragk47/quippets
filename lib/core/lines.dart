import 'dart:math';

import 'package:flutter/services.dart';

import 'models.dart';
import 'state.dart';

/// What a pet can say. New kinds go at the end, so saved mixes keep
/// encoding the same way; [personalities] sets the order in the sheet.
enum Cat { random, sound, fortune, pun, quote, pep, roast, take, cheesy, fact, word, day, riddle, office, rap, quiz }

class CatMeta {
  final String label;
  final String desc;
  final String tag;
  final Color dot;
  const CatMeta(this.label, this.desc, this.tag, this.dot);
}

const catMeta = <Cat, CatMeta>{
  Cat.random: CatMeta('Random', 'A bit of everything', 'random', Color(0xFFF4EFFC)),
  Cat.sound: CatMeta('Sounds', 'Just their noises', 'sound', Color(0xFFA79FC4)),
  Cat.fortune: CatMeta('Fortune cookie', 'Little predictions', 'fortune', Color(0xFFE0533D)),
  Cat.pun: CatMeta('Puns', 'Wordplay about everything', 'pun', Color(0xFFFFCF4A)),
  Cat.quote: CatMeta('Quotes', 'Small wise lines', 'quote', Color(0xFFD9C8FF)),
  Cat.pep: CatMeta('Pep talks', 'Tiny doses of motivation', 'pep talk', Color(0xFF9BE7FF)),
  Cat.roast: CatMeta('Gentle roasts', 'Teasing, always kind', 'gentle roast', Color(0xFFFF5C8A)),
  Cat.take: CatMeta('Hot takes', 'Silly strong opinions', 'hot take', Color(0xFFFF9F43)),
  Cat.cheesy: CatMeta('Cheesy lines', 'Sweet things about you', 'cheesy line', Color(0xFFFFB3D1)),
  Cat.fact: CatMeta('Fun facts', 'Real, checked facts', 'fun fact', Color(0xFF7CD4FF)),
  Cat.word: CatMeta('New words', 'A new word on every boop', 'new word', Color(0xFF6EE7B7)),
  Cat.day: CatMeta('This week in history', 'History from around today', 'this week in history', Color(0xFFD6B98C)),
  Cat.riddle: CatMeta('Riddles', 'Tap again for the answer', 'riddle', Color(0xFFC9A9FF)),
  Cat.office: CatMeta('Office memes', 'Jokes about work life', 'office meme', Color(0xFF8FA8C8)),
  Cat.rap: CatMeta('Rap verses', 'Original bars, two lines each', 'rap verse', Color(0xFFB8F05E)),
  Cat.quiz: CatMeta('Quiz', 'General knowledge, tap to answer', 'quiz', Color(0xFF4FD1C5)),
};

Cat catFromName(String? n) => Cat.values.firstWhere((c) => c.name == n, orElse: () => Cat.random);

/// A personality: a few kinds of lines that go together. Every category but
/// Sounds is in exactly one (sounds come with petting, tossing and waking,
/// not as something to pick). Order = order in the sheet.
/// [look] is how the pet looks beside it in the sheet: a mood from [Mood]
/// (lib/stage/face.dart) and an optional accessory (see personality_face.dart).
class Personality {
  final String name;
  final String vibe;
  final List<Cat> cats;
  final String mood;
  final String? wear;
  const Personality(this.name, this.vibe, this.cats, {required this.mood, this.wear});
}

const personalities = <Personality>[
  Personality('Goofball', 'Jokes and brain teasers', [Cat.pun, Cat.riddle], mood: 'wink', wear: 'party_hat'),
  Personality('Sassy', 'Teasing and strong opinions', [Cat.roast, Cat.take], mood: 'smug'),
  Personality('Sweetheart', 'Kind words and cheering you on', [Cat.cheesy, Cat.pep], mood: 'love'),
  Personality('Mystic', 'Wisdom and little predictions', [Cat.fortune, Cat.quote], mood: 'bliss', wear: 'sparkles'),
  Personality('Corporate buddy', 'Speaks fluent jargon, means none of it', [Cat.office], mood: 'bored', wear: 'tie'),
  Personality('Rapper', 'Small pet, big bars', [Cat.rap], mood: 'joy', wear: 'shades_chain'),
  Personality('Brainy', 'Facts, quizzes, words and history', [Cat.fact, Cat.quiz, Cat.word, Cat.day], mood: 'curious', wear: 'glasses'),
];

/// What a pet says: Random, or any mix of categories, which the app calls
/// traits (a whole personality, several, or a custom pick). Saved as a string in `says`: "random", or the
/// category names in [Cat] order joined with "+" ("pun+riddle"). A single
/// category is just its name, as before, so old saves and backups still load,
/// and the widget's queue keys (`queue.<pet>.<says>`) stay the same.
class Says {
  final Set<Cat> cats; // empty = Random
  const Says(this.cats);
  static const random = Says({});

  bool get isRandom => cats.isEmpty;

  factory Says.parse(String? raw) {
    if (raw == null || raw.isEmpty) return random;
    // Sounds aren't a choice any more: a pet saved on "sound" goes back to Random.
    final picked = raw.split('+').map((n) => catFromName(n.trim())).where((c) => c != Cat.random && c != Cat.sound).toSet();
    return Says(picked);
  }

  /// In [Cat] order, so the same pick always saves the same way.
  List<Cat> get ordered => Cat.values.where(cats.contains).toList();

  String encode() => isRandom ? Cat.random.name : ordered.map((c) => c.name).join('+');

  /// Name for the pet page and the sheet's footer: "Random", a personality
  /// ("Rapper"), two whole personalities ("Sassy + Brainy"), or "Custom"
  /// for anything else (a single trait, a personality plus a trait, or more
  /// than two personalities).
  String get label {
    if (isRandom) return catMeta[Cat.random]!.label;
    final whole = personalities.where((p) => p.cats.every(cats.contains)).toList();
    final covered = whole.expand((p) => p.cats).toSet();
    if (covered.length != cats.length || whole.isEmpty || whole.length > 2) return 'Custom';
    return whole.map((p) => p.name).join(' + ');
  }

  @override
  bool operator ==(Object other) => other is Says && other.cats.length == cats.length && other.cats.containsAll(cats);

  @override
  int get hashCode => Object.hashAllUnordered(cats);
}

/// One line in a speech bubble, always with its category tag.
class Line {
  final String tag;
  final Color dot;
  final String text;
  final String? answer; // riddles only
  final Cat? cat;

  /// Quiz only: three choices (already shuffled) and which one is right.
  /// On the pet page they're buttons; everywhere else (widgets, share card)
  /// the line is shown as [flatText] and answered like a riddle.
  final List<String>? options;
  final int correct;
  const Line(this.tag, this.dot, this.text, {this.answer, this.cat, this.options, this.correct = 0});

  bool get isQuiz => options != null;

  static const _letters = ['A', 'B', 'C', 'D'];

  /// The question with its choices written out: "Q?\nA) x · B) y · C) z".
  String get flatText {
    final o = options;
    if (o == null) return text;
    return '$text\n${[for (var i = 0; i < o.length; i++) '${_letters[i]}) ${o[i]}'].join(' · ')}';
  }

  /// What a widget shows on the next tap: the riddle's answer, or "B) Oslo".
  String? get flatAnswer {
    final o = options;
    if (o == null) return answer;
    return '${_letters[correct]}) ${o[correct]}';
  }
}

class _DayEntry {
  final int month;
  final int day;
  final int year;
  final String text;
  const _DayEntry(this.month, this.day, this.year, this.text);
  int get doy => DateTime(2001, month, day).difference(DateTime(2001, 1, 1)).inDays;
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// The copy, loaded from assets/lines/*.txt (one line each; # = comment).
class LineLibrary {
  final Map<Cat, List<String>> plain;
  final List<List<String>> riddles; // [question, answer]
  final List<List<String>> words; // [word, meaning]
  final List<_DayEntry> days;
  final List<List<String>> quizzes; // [question, right answer, wrong, wrong]

  LineLibrary(this.plain, this.riddles, this.words, this.days, this.quizzes);

  static Future<List<String>> _read(String name) async {
    final raw = await rootBundle.loadString('assets/lines/$name.txt');
    return raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();
  }

  static Future<LineLibrary> load() async {
    const cats = [Cat.fortune, Cat.pun, Cat.quote, Cat.pep, Cat.roast, Cat.take, Cat.cheesy, Cat.fact, Cat.office, Cat.rap];
    final names = [...cats.map((c) => c.name), 'riddle', 'word', 'day', 'quiz'];
    final all = await Future.wait(names.map(_read)); // all files at once
    final plain = <Cat, List<String>>{for (var i = 0; i < cats.length; i++) cats[i]: all[i]};
    final riddles = all[cats.length]
        .where((l) => l.contains('||'))
        .map((l) => l.split('||').map((s) => s.trim()).toList())
        .toList();
    final words = all[cats.length + 1]
        .where((l) => l.contains('|'))
        .map((l) => l.split('|').map((s) => s.trim()).toList())
        .toList();
    final days = <_DayEntry>[];
    for (final l in all[cats.length + 2]) {
      final p = l.split('|').map((s) => s.trim()).toList();
      if (p.length < 3) continue;
      final md = p[0].split('-');
      if (md.length != 2) continue;
      final m = int.tryParse(md[0]);
      final d = int.tryParse(md[1]);
      final y = int.tryParse(p[1]);
      if (m == null || d == null || y == null) continue;
      days.add(_DayEntry(m, d, y, p.sublist(2).join(' | ')));
    }
    final quizzes = all[cats.length + 3]
        .map((l) => l.split('||').map((s) => s.trim()).toList())
        .where((q) => q.length >= 3 && q.every((s) => s.isNotEmpty))
        .toList();
    return LineLibrary(plain, riddles, words, days, quizzes);
  }

  int count(Cat c) {
    switch (c) {
      case Cat.riddle:
        return riddles.length;
      case Cat.word:
        return words.length;
      case Cat.day:
        return days.length;
      case Cat.quiz:
        return quizzes.length;
      default:
        return plain[c]?.length ?? 0;
    }
  }
}

/// Picks lines. All the 'no repeats' rules live here and nowhere else.
class LinePicker {
  final LineLibrary lib;
  final AppState s;
  final Random _rng = Random();

  LinePicker(this.lib, this.s);

  static const _randomPool = [
    Cat.fortune, Cat.pun, Cat.quote, Cat.pep, Cat.roast, Cat.take, Cat.cheesy,
    Cat.fact, Cat.word, Cat.day, Cat.riddle, Cat.office, Cat.rap, Cat.quiz,
  ];

  Line _line(Cat c, String text, {String? answer, String? tag}) =>
      Line(tag ?? catMeta[c]!.tag, catMeta[c]!.dot, text, answer: answer, cat: c);

  /// Shuffle bag: every index once before any repeats, and a new bag never
  /// starts with the one just shown. If the list grew since the bag was made
  /// (an app update added lines), the new lines are shuffled into the current
  /// bag so they show up soon instead of after the old bag runs out.
  int _draw(String key, int n) {
    if (n <= 1) return 0;
    var bag = s.bags[key];
    final built = s.bagN[key];
    if (bag != null && bag.isNotEmpty && built != null && built < n && !bag.any((i) => i >= n)) {
      bag = [...bag, for (var i = built; i < n; i++) i]..shuffle(_rng);
    } else if (bag == null || bag.isEmpty || bag.any((i) => i >= n) || built == null || built > n) {
      // (built == null: a bag saved before sizes were tracked, so rebuild it once.)
      bag = List<int>.generate(n, (i) => i)..shuffle(_rng);
      if (bag.last == s.lastIdx[key]) {
        final t = bag.removeLast();
        bag.insert(0, t);
      }
    }
    final v = bag.removeLast();
    s.bags[key] = bag;
    s.bagN[key] = n;
    s.lastIdx[key] = v;
    return v;
  }

  bool _has(Pet pet, Cat x) {
    if (x == Cat.sound) return true;
    if (x == Cat.pun) return pet.puns.isNotEmpty || lib.count(x) > 0;
    return lib.count(x) > 0;
  }

  /// The next line for [mode]. Random: any category but Sounds, never the
  /// same category twice in a row, history at most once a day. A mix: one of
  /// the picked categories, each as likely as the others (so a small one like
  /// riddles isn't drowned out), never the same one twice in a row.
  Line next(Pet pet, Says mode, String displayName) {
    final today = dayKey(DateTime.now());
    Cat c;
    if (mode.cats.length == 1) {
      c = mode.cats.first;
    } else if (!mode.isRandom) {
      final ok = mode.ordered.where((x) => _has(pet, x)).toList();
      final fresh = ok.where((x) => x.name != s.lastCat[pet.id]).toList();
      final pool = fresh.isNotEmpty ? fresh : ok;
      c = pool.isEmpty ? Cat.sound : pool[_rng.nextInt(pool.length)];
      s.lastCat[pet.id] = c.name;
    } else {
      final pool = _randomPool.where((x) {
        if (x.name == s.lastCat[pet.id]) return false;
        if (x == Cat.day && s.shownOn['day:${pet.id}'] == today) return false;
        if (x == Cat.pun) return pet.puns.isNotEmpty || lib.count(x) > 0;
        return lib.count(x) > 0;
      }).toList();
      c = pool.isEmpty ? Cat.sound : pool[_rng.nextInt(pool.length)];
      s.lastCat[pet.id] = c.name;
    }
    final line = _pick(pet, c, displayName);
    if (c == Cat.day) s.shownOn['day:${pet.id}'] = today;
    s.touch(notify: false);
    return line;
  }

  Line _pick(Pet pet, Cat c, String displayName) {
    final fallback = _line(Cat.sound, pet.soundLine);
    if (c == Cat.sound || c == Cat.random) {
      if (pet.sounds.length < 2) return fallback;
      return _line(Cat.sound, pet.sounds[_draw('sound:${pet.id}', pet.sounds.length)]);
    }
    if (c == Cat.pun) {
      // About 40% the pet's own puns (about itself, often at its own expense),
      // the rest from the shared pool of wordplay about everything else.
      final general = lib.plain[Cat.pun] ?? const <String>[];
      if (pet.puns.isNotEmpty && (general.isEmpty || _rng.nextDouble() < 0.4)) {
        return _line(c, pet.puns[_draw('pun:${pet.id}', pet.puns.length)]);
      }
      if (general.isEmpty) return fallback;
      return _line(c, general[_draw('pun', general.length)]);
    }
    if (c == Cat.fact) {
      final general = lib.plain[Cat.fact] ?? const <String>[];
      if (pet.facts.isNotEmpty && (general.isEmpty || _rng.nextDouble() < 0.3)) {
        return _line(c, pet.facts[_draw('pfact:${pet.id}', pet.facts.length)]);
      }
      if (general.isEmpty) return fallback;
      return _line(c, general[_draw('fact', general.length)]);
    }
    if (c == Cat.riddle) {
      if (lib.riddles.isEmpty) return fallback;
      final r = lib.riddles[_draw('riddle', lib.riddles.length)];
      return _line(c, r[0], answer: r.length > 1 ? r[1] : '');
    }
    if (c == Cat.quiz) {
      if (lib.quizzes.isEmpty) return fallback;
      final q = lib.quizzes[_draw('quiz', lib.quizzes.length)];
      // The right answer is listed first in the file; shuffle where it sits.
      final order = List<int>.generate(q.length - 1, (i) => i + 1)..shuffle(_rng);
      return Line(catMeta[c]!.tag, catMeta[c]!.dot, q[0],
          cat: c, options: [for (final i in order) q[i]], correct: order.indexOf(1));
    }
    if (c == Cat.word) {
      if (lib.words.isEmpty) return fallback;
      // Shuffle bag: a different word on every boop, no repeats until all have been shown.
      final w = lib.words[_draw('word', lib.words.length)];
      final word = w[0].isEmpty ? w[0] : '${w[0][0].toUpperCase()}${w[0].substring(1)}';
      return _line(c, '$word: ${w.length > 1 ? w[1] : ''}.');
    }
    if (c == Cat.day) return _onThisDay(pet);
    final list = lib.plain[c] ?? const <String>[];
    if (list.isEmpty) return fallback;
    var text = list[_draw(c.name, list.length)];
    if (const {Cat.roast, Cat.office, Cat.rap}.contains(c)) {
      text = text
          .replaceAll('{boops}', '${s.todayBoops(pet.id)}')
          .replaceAll('{total}', '${s.boops[pet.id] ?? 0}')
          .replaceAll('{pet}', displayName);
    }
    // Rap verses are written "line one / line two" and show on two lines.
    if (c == Cat.rap) text = text.replaceAll(' / ', '\n');
    return _line(c, text);
  }

  /// History from within a week either side of today. Shuffle bag per day,
  /// so a pet goes through every entry in the window before repeating.
  Line _onThisDay(Pet pet) {
    if (lib.days.isEmpty) return _line(Cat.sound, pet.soundLine);
    final now = DateTime.now();
    final doy = DateTime(2001, now.month, now.day).difference(DateTime(2001, 1, 1)).inDays;
    int dist(_DayEntry e) {
      final raw = (e.doy - doy).abs();
      return min(raw, 365 - raw);
    }

    String fmt(_DayEntry e) => '${e.day} ${_months[e.month - 1]} ${e.year}: ${e.text}';
    var week = lib.days.where((e) => dist(e) <= 7).toList();
    if (week.isEmpty) {
      // Shouldn't happen with the current file; fall back to the closest entries.
      final closest = lib.days.map(dist).reduce(min);
      week = lib.days.where((e) => dist(e) == closest).toList();
    }
    // Drop bags from earlier days so storage doesn't grow.
    final key = 'week:$doy';
    bool stale(String k) => (k.startsWith('week:') && k != key) || k.startsWith('day:');
    s.bags.removeWhere((k, _) => stale(k));
    s.bagN.removeWhere((k, _) => stale(k));
    s.lastIdx.removeWhere((k, _) => stale(k));
    return _line(Cat.day, fmt(week[_draw(key, week.length)]));
  }


  Line cheesy(Pet pet) => _pick(pet, Cat.cheesy, pet.name);

  static Line special(String tag, String text, {Color dot = const Color(0xFFFFCF4A)}) => Line(tag, dot, text);
}
