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
  Personality('Corporate buddy', 'Speaks fluent jargon, means none of it', [Cat.office], mood: 'bored', wear: 'badge'),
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

  /// The line's fingerprint ([lineId]), for lines from the copy. Widgets
  /// hand it back when they show the line, so it counts as seen then.
  final String? id;
  const Line(this.tag, this.dot, this.text, {this.answer, this.cat, this.options, this.correct = 0, this.id});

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

/// A line's fingerprint: a hash of its words (lowercased, punctuation and
/// spacing ignored), so it stays the same wherever the line sits in its file
/// and through punctuation fixes, and changes when the wording changes.
/// FNV-1a, 32 bits, in base 36. Written with shifts so it gives the same
/// answer on the web (where ints are doubles) as in the apps.
String lineId(String text) {
  final words = _wordRe.allMatches(text.toLowerCase()).map((m) => m[0]).join(' ');
  var h = 0x811c9dc5;
  for (final c in words.codeUnits) {
    h ^= c;
    h = (h + (h << 1) + (h << 4) + (h << 7) + (h << 8) + (h << 24)) & 0xFFFFFFFF;
  }
  return h.toRadixString(36);
}

final _wordRe = RegExp(r'[\p{L}\p{N}]+', unicode: true);

class _DayEntry {
  final int month;
  final int day;
  final int year;
  final String text;
  const _DayEntry(this.month, this.day, this.year, this.text);
  int get doy => DateTime(2001, month, day).difference(DateTime(2001, 1, 1)).inDays;
  String get id => lineId('$month $day $year $text');
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// The copy, loaded from assets/lines/*.txt (one line each; # = comment).
class LineLibrary {
  final Map<Cat, List<String>> plain;
  final List<List<String>> riddles; // [question, answer]
  final List<List<String>> words; // [word, meaning]
  final List<_DayEntry> days;
  final List<List<String>> quizzes; // [question, right answer, wrong, wrong]

  LineLibrary(this.plain, this.riddles, this.words, this.days, this.quizzes)
      : plainIds = {for (final e in plain.entries) e.key: [for (final t in e.value) lineId(t)]},
        riddleIds = [for (final r in riddles) lineId(r.join(' '))],
        wordIds = [for (final w in words) lineId(w[0])],
        quizIds = [for (final q in quizzes) lineId('${q[0]} ${q[1]}')];

  // Fingerprints, in the same order as the lists above.
  final Map<Cat, List<String>> plainIds;
  final List<String> riddleIds;
  final List<String> wordIds;
  final List<String> quizIds;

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
///
/// Every line has a fingerprint ([lineId]) and [AppState.seen] remembers when
/// each one was last shown. A pick is a random line you haven't seen yet;
/// once you've seen them all, a random one from the half you saw longest ago,
/// so nothing comes back soon. New lines from an app update are the only
/// unseen ones, so they show up first. Lines waiting in a home-screen
/// widget's queue are [reserved]: the app skips them while it can, and they
/// count as seen only when the widget shows them.
class LinePicker {
  final LineLibrary lib;
  final AppState s;
  final Pet? Function(String id)? petById;
  final Random _rng;

  LinePicker(this.lib, this.s, {this.petById, Random? rng}) : _rng = rng ?? Random();

  /// A pet's own puns and facts (about itself) are this many times as likely
  /// as any one shared line, so they turn up often without wearing out.
  static const ownWeight = 3.0;

  /// In Random, a category you've read every line of is picked this much as
  /// often as one with lines still to read.
  static const readWeight = 0.35;

  /// Words not to give away: Chewed word's answers for the next few days
  /// (further ahead for lines that wait in a widget's queue). Set at boot.
  Set<String> Function(bool forWidget)? secretWords;

  /// Fingerprints of lines sitting in widget queues ([setReserved]).
  final Set<String> reserved = {};

  static const _randomPool = [
    Cat.fortune, Cat.pun, Cat.quote, Cat.pep, Cat.roast, Cat.take, Cat.cheesy,
    Cat.fact, Cat.word, Cat.day, Cat.riddle, Cat.office, Cat.rap, Cat.quiz,
  ];

  // A pet's own lines as fingerprints, worked out once per pet.
  final Map<String, ({List<String> puns, List<String> facts, List<String> sounds})> _petIds = {};
  ({List<String> puns, List<String> facts, List<String> sounds}) _own(Pet p) => _petIds[p.id] ??= (
        puns: [for (final t in p.puns) lineId(t)],
        facts: [for (final t in p.facts) lineId(t)],
        // Sounds are short and shared ("Meow!"), so they're kept per pet.
        sounds: [for (final t in p.sounds) lineId('${p.id} $t')],
      );

  Line _line(Cat c, String text, String? id, {String? answer}) =>
      Line(catMeta[c]!.tag, catMeta[c]!.dot, text, answer: answer, cat: c, id: id);

  /// Marks a line as shown just now.
  void _mark(String id) => s.seen[id] = ++s.seenN;

  /// Sets a line aside for a widget. [_resAt] remembers when, so a small
  /// pool that's all queued (a pet's sounds) still goes round in turn.
  void _reserve(String id) {
    reserved.add(id);
    _resAt[id] = s.seenN + ++_resN;
  }

  final Map<String, int> _resAt = {};
  int _resN = 0;

  /// When a line was last shown or queued; -1 if never.
  int _recent(String id) => max(s.seen[id] ?? -1, _resAt[id] ?? -1);

  /// What's waiting in widget queues now (WidgetSync calls this on every
  /// sync). Lines that left the queues unread are free again.
  void setReserved(Set<String> ids) {
    reserved
      ..clear()
      ..addAll(ids);
    _resAt.removeWhere((id, _) => !ids.contains(id));
  }

  /// Lines a widget showed (it hands back their fingerprints).
  void markSeen(Iterable<String> ids) {
    for (final id in ids) {
      reserved.remove(id);
      _mark(id);
    }
    s.touch(notify: false);
  }

  /// Picks one of [ids] (each with a weight, 1 if [weights] is null) and
  /// returns its index. With [reserve], the line is set aside for a widget
  /// instead of marked as seen. [skip] are lines not to show for now.
  int _choose(List<String> ids, {List<double>? weights, bool reserve = false, Set<String> skip = const {}}) {
    if (ids.length <= 1) {
      if (ids.isNotEmpty) reserve ? _reserve(ids[0]) : _mark(ids[0]);
      return 0;
    }
    var pool = [for (var i = 0; i < ids.length; i++) if (!reserved.contains(ids[i]) && !skip.contains(ids[i])) i];
    if (pool.isEmpty) pool = [for (var i = 0; i < ids.length; i++) if (!skip.contains(ids[i])) i];
    if (pool.isEmpty) pool = [for (var i = 0; i < ids.length; i++) i];
    var choices = [for (final i in pool) if (_recent(ids[i]) < 0) i];
    if (choices.isEmpty) {
      // Seen them all: pick from the half seen longest ago.
      pool.sort((a, b) => _recent(ids[a]).compareTo(_recent(ids[b])));
      choices = pool.sublist(0, (pool.length / 2).ceil());
    }
    var pick = choices[_rng.nextInt(choices.length)];
    final w = weights;
    if (w != null) {
      final total = choices.fold<double>(0, (t, i) => t + w[i]);
      var r = _rng.nextDouble() * total;
      for (final i in choices) {
        r -= w[i];
        if (r <= 0) {
          pick = i;
          break;
        }
      }
    }
    reserve ? _reserve(ids[pick]) : _mark(ids[pick]);
    return pick;
  }

  /// True if [ids] has a line not seen and not waiting in a widget.
  bool _fresh(List<String> ids) => ids.any((id) => !s.seen.containsKey(id) && !reserved.contains(id));

  bool _has(Pet pet, Cat x) {
    if (x == Cat.sound) return true;
    if (x == Cat.pun) return pet.puns.isNotEmpty || lib.count(x) > 0;
    return lib.count(x) > 0;
  }

  final Map<String, List<String>> _mixed = {}; // a pet's own + shared puns/facts

  List<String> _idsOf(Pet pet, Cat c) {
    switch (c) {
      case Cat.pun:
        return _mixed['pun:${pet.id}'] ??= [..._own(pet).puns, ...?lib.plainIds[Cat.pun]];
      case Cat.fact:
        return _mixed['fact:${pet.id}'] ??= [..._own(pet).facts, ...?lib.plainIds[Cat.fact]];
      case Cat.riddle:
        return lib.riddleIds;
      case Cat.word:
        return lib.wordIds;
      case Cat.quiz:
        return lib.quizIds;
      case Cat.day:
        return [for (final e in _week()) e.id];
      default:
        return lib.plainIds[c] ?? const [];
    }
  }

  /// The next line for [mode]. Random: any category but Sounds, never the
  /// same category twice in a row, history at most once a day, and categories
  /// you've read all of come up less. A mix: one of the picked categories,
  /// each as likely as the others (so a small one like riddles isn't drowned
  /// out), never the same one twice in a row. With [reserve] the line goes to
  /// a widget's queue (see [reserved]).
  Line next(Pet pet, Says mode, String displayName, {bool reserve = false}) {
    if (s.bags.isNotEmpty) _migrate();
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
        // A widget may show its queue days later, when "this week" is over.
        if (x == Cat.day && (reserve || s.shownOn['day:${pet.id}'] == today)) return false;
        if (x == Cat.pun) return pet.puns.isNotEmpty || lib.count(x) > 0;
        return lib.count(x) > 0;
      }).toList();
      if (pool.isEmpty) {
        c = Cat.sound;
      } else {
        final w = [for (final x in pool) _fresh(_idsOf(pet, x)) ? 1.0 : readWeight];
        var r = _rng.nextDouble() * w.fold<double>(0, (a, b) => a + b);
        var i = 0;
        while (i < pool.length - 1 && (r -= w[i]) > 0) {
          i++;
        }
        c = pool[i];
      }
      s.lastCat[pet.id] = c.name;
    }
    final line = _pick(pet, c, displayName, reserve: reserve);
    if (c == Cat.day && !reserve) s.shownOn['day:${pet.id}'] = today;
    s.touch(notify: false);
    return line;
  }

  Line _pick(Pet pet, Cat c, String displayName, {bool reserve = false}) {
    final own = _own(pet);
    Line sound() {
      if (pet.sounds.isEmpty) return _line(Cat.sound, pet.soundLine, null);
      final i = _choose(own.sounds, reserve: reserve);
      return _line(Cat.sound, pet.sounds[i], own.sounds[i]);
    }

    if (c == Cat.sound || c == Cat.random) return sound();
    if (c == Cat.pun || c == Cat.fact) {
      // The pet's own lines and the shared ones in one pool; its own weigh more.
      final mine = c == Cat.pun ? pet.puns : pet.facts;
      final shared = lib.plain[c] ?? const <String>[];
      if (mine.isEmpty && shared.isEmpty) return sound();
      final ids = _idsOf(pet, c);
      final w = [for (var i = 0; i < ids.length; i++) i < mine.length ? ownWeight : 1.0];
      final i = _choose(ids, weights: w, reserve: reserve);
      final id = ids[i];
      return _line(c, i < mine.length ? mine[i] : shared[i - mine.length], id);
    }
    if (c == Cat.riddle) {
      if (lib.riddles.isEmpty) return sound();
      final i = _choose(lib.riddleIds, reserve: reserve);
      final r = lib.riddles[i];
      return _line(c, r[0], lib.riddleIds[i], answer: r.length > 1 ? r[1] : '');
    }
    if (c == Cat.quiz) {
      if (lib.quizzes.isEmpty) return sound();
      return _quizLine(reserve: reserve);
    }
    if (c == Cat.word) {
      if (lib.words.isEmpty) return sound();
      final secret = secretWords?.call(reserve) ?? const <String>{};
      final i = _choose(lib.wordIds, reserve: reserve, skip: {for (final w in secret) lineId(w)});
      final w = lib.words[i];
      final word = w[0].isEmpty ? w[0] : '${w[0][0].toUpperCase()}${w[0].substring(1)}';
      return _line(c, '$word: ${w.length > 1 ? w[1] : ''}.', lib.wordIds[i]);
    }
    if (c == Cat.day) {
      final week = _week();
      if (week.isEmpty) return sound();
      final ids = [for (final e in week) e.id];
      final i = _choose(ids, reserve: reserve);
      final e = week[i];
      return _line(Cat.day, '${e.day} ${_months[e.month - 1]} ${e.year}: ${e.text}', ids[i]);
    }
    final list = lib.plain[c] ?? const <String>[];
    if (list.isEmpty) return sound();
    final ids = lib.plainIds[c]!;
    // A widget may say its lines much later, so none with a boop count in it.
    final i = _choose(ids, reserve: reserve, skip: reserve ? _counted(c, list, ids) : const {});
    var text = list[i];
    if (const {Cat.roast, Cat.office, Cat.rap}.contains(c)) {
      text = _count(text, '{boops}', s.todayBoops(pet.id));
      text = _count(text, '{total}', s.boops[pet.id] ?? 0).replaceAll('{pet}', displayName);
    }
    // Rap verses are written "line one / line two" and show on two lines.
    if (c == Cat.rap) text = text.replaceAll(' / ', '\n');
    return _line(c, text, ids[i]);
  }

  /// Fills in a boop count, "1 boop" and "1 time" included.
  static String _count(String text, String token, int n) {
    if (n == 1) text = text.replaceAll('$token boops', '1 boop').replaceAll('$token times', '1 time');
    return text.replaceAll(token, '$n');
  }

  final Map<Cat, Set<String>> _countedIds = {};

  /// The lines of [c] that mention how often the pet's been booped.
  Set<String> _counted(Cat c, List<String> list, List<String> ids) =>
      _countedIds[c] ??= {for (var i = 0; i < list.length; i++) if (list[i].contains('{boops}') || list[i].contains('{total}')) ids[i]};

  Line _quizLine({bool reserve = false}) {
    final i = _choose(lib.quizIds, reserve: reserve);
    final q = lib.quizzes[i];
    // The right answer is listed first in the file; shuffle where it sits.
    final order = List<int>.generate(q.length - 1, (i) => i + 1)..shuffle(_rng);
    return Line(catMeta[Cat.quiz]!.tag, catMeta[Cat.quiz]!.dot, q[0],
        cat: Cat.quiz, options: [for (final i in order) q[i]], correct: order.indexOf(1), id: lib.quizIds[i]);
  }

  /// The next question for the Quiz in Play. The same questions and the same
  /// memory as pets with a Quiz trait: one seen here counts as seen there.
  /// Doesn't touch what any pet says next.
  Line quiz() {
    if (s.bags.isNotEmpty) _migrate();
    final l = _quizLine();
    s.touch(notify: false);
    return l;
  }

  /// History from within a week either side of today.
  List<_DayEntry> _week() {
    if (lib.days.isEmpty) return const [];
    final now = DateTime.now();
    final doy = DateTime(2001, now.month, now.day).difference(DateTime(2001, 1, 1)).inDays;
    if (_weekDoy == doy && _weekCache != null) return _weekCache!;
    int dist(_DayEntry e) {
      final raw = (e.doy - doy).abs();
      return min(raw, 365 - raw);
    }

    var week = lib.days.where((e) => dist(e) <= 7).toList();
    if (week.isEmpty) {
      // Shouldn't happen with the current file; fall back to the closest entries.
      final closest = lib.days.map(dist).reduce(min);
      week = lib.days.where((e) => dist(e) == closest).toList();
    }
    _weekDoy = doy;
    return _weekCache = week;
  }

  int? _weekDoy;
  List<_DayEntry>? _weekCache;

  /// Turns shuffle bags (before 21 Dec 2026) into [AppState.seen]: every
  /// line already drawn from a bag counts as seen, the last one drawn most
  /// recently. Bags made for a list that has since changed size can't be
  /// matched to lines any more and are dropped. Runs once, and again if an
  /// old backup is loaded.
  void _migrate() {
    List<String>? idsFor(String key) {
      final cut = key.indexOf(':');
      if (cut < 0) {
        switch (key) {
          case 'riddle':
            return lib.riddleIds;
          case 'word':
            return lib.wordIds;
          case 'quiz':
            return lib.quizIds;
        }
        final c = Cat.values.where((x) => x.name == key);
        return c.isEmpty ? null : lib.plainIds[c.first];
      }
      final pet = petById?.call(key.substring(cut + 1));
      if (pet == null) return null;
      switch (key.substring(0, cut)) {
        case 'pun':
          return _own(pet).puns;
        case 'pfact':
          return _own(pet).facts;
        case 'sound':
          return _own(pet).sounds;
      }
      return null; // week:<day> bags: history moves on daily anyway
    }

    for (final e in s.bags.entries) {
      final ids = idsFor(e.key);
      if (ids == null || s.bagN[e.key] != ids.length) continue;
      final left = e.value.toSet();
      final last = s.lastIdx[e.key];
      for (var i = 0; i < ids.length; i++) {
        if (!left.contains(i) && i != last) s.seen.putIfAbsent(ids[i], () => ++s.seenN);
      }
      if (last != null && last < ids.length) _mark(ids[last]);
    }
    s.bags = {};
    s.bagN = {};
    s.lastIdx = {};
    s.touch(notify: false);
  }

  Line cheesy(Pet pet) => _pick(pet, Cat.cheesy, pet.name);

  static Line special(String tag, String text, {Color dot = const Color(0xFFFFCF4A)}) => Line(tag, dot, text);
}
