import 'dart:math';

import 'packs.dart';

/// The daily games, in the order the Play sheet lists them.
enum GameId { lineup, walk, seating, chewed }

/// Where a game stands today.
enum GameStatus { fresh, started, solved, lost }

/// One day's go at a game: the rules and moves, with nothing about how it
/// looks. Saved after every move ([toJson]) and picked up again from there.
abstract class DayGame {
  /// The day this puzzle belongs to, even if midnight passes while it's open.
  final int day;
  DayGame(this.day);

  GameId get id;
  bool get started;
  bool get won;
  bool get lost => false;
  bool get over => won || lost;

  /// The line under its name in the Play sheet once it's started.
  String get note;

  /// "3 of 5 tries": what a shared picture says.
  String get score;

  Map<String, dynamic> get moves;

  GameStatus get status => won
      ? GameStatus.solved
      : lost
          ? GameStatus.lost
          : started
              ? GameStatus.started
              : GameStatus.fresh;

  Map<String, dynamic> toJson() => {'day': day, 'status': status.name, 'note': note, 'moves': moves};
}

/// A saved game's moves, if it was saved on [day]. Anything else starts afresh.
Map<String, dynamic>? movesOf(Map<String, dynamic>? saved, int day) {
  if (saved == null || saved['day'] != day) return null;
  final m = saved['moves'];
  return m is Map ? Map<String, dynamic>.from(m) : null;
}

/// Runs [read]; a damaged save leaves the game as new instead of crashing.
void _restore(void Function() read, void Function() clear) {
  try {
    read();
  } catch (_) {
    clear();
  }
}

// ---------- Secret line-up ----------

/// What a guess says about one pet: right pet and spot, hiding in another
/// spot, or not hiding at all.
enum Clue { right, near, no }

class LineupGame extends DayGame {
  static const spots = 4, tries = 5;
  final LineupPuzzle puzzle;

  /// Guesses so far, each four pets left to right.
  final List<List<String>> past = [];

  /// The guess being made; null = an empty spot.
  List<String?> now = List.filled(spots, null);

  LineupGame(super.day, this.puzzle, [Map<String, dynamic>? moves]) {
    if (moves == null) return;
    _restore(() {
      for (final g in moves['past'] as List) {
        final guess = (g as List).cast<String>();
        if (guess.length != spots || guess.any((p) => !puzzle.pets.contains(p))) throw const FormatException();
        past.add(guess.toList());
      }
      if (past.length > tries) throw const FormatException();
      final n = (moves['now'] as List).cast<String?>().toList();
      if (n.length == spots && n.every((p) => p == null || puzzle.pets.contains(p))) now = n;
    }, past.clear);
  }

  @override
  GameId get id => GameId.lineup;
  @override
  bool get started => past.isNotEmpty || now.any((p) => p != null);
  @override
  bool get won => past.isNotEmpty && cluesFor(past.last).every((c) => c == Clue.right);
  @override
  bool get lost => !won && past.length >= tries;
  @override
  String get note => won
      ? 'Solved in ${past.length} ${past.length == 1 ? 'try' : 'tries'}'
      : lost
          ? 'They got away this time'
          : '${past.length} of $tries tries used';
  @override
  String get score => won ? '${past.length} of $tries tries' : 'They got away';
  @override
  Map<String, dynamic> get moves => {'past': past, 'now': now};

  List<Clue> cluesFor(List<String> guess) => [
        for (var i = 0; i < spots; i++)
          puzzle.hidden[i] == guess[i]
              ? Clue.right
              : puzzle.hidden.contains(guess[i])
                  ? Clue.near
                  : Clue.no,
      ];

  /// The best clue so far about each pet guessed, from the first [guesses].
  Map<String, Clue> known([int? guesses]) {
    final out = <String, Clue>{};
    for (final g in past.take(guesses ?? past.length)) {
      final c = cluesFor(g);
      for (var i = 0; i < spots; i++) {
        if (out[g[i]] != Clue.right) out[g[i]] = c[i];
      }
    }
    return out;
  }

  /// Which pets have been found in their spot.
  List<String?> found([int? guesses]) {
    final out = List<String?>.filled(spots, null);
    for (final g in past.take(guesses ?? past.length)) {
      for (var i = 0; i < spots; i++) {
        if (puzzle.hidden[i] == g[i]) out[i] = g[i];
      }
    }
    return out;
  }

  bool get full => now.every((p) => p != null);

  /// Puts a pet in the first empty spot, or takes it out again.
  void pick(String pet) {
    if (over) return;
    final at = now.indexOf(pet);
    if (at >= 0) {
      now[at] = null;
      return;
    }
    final free = now.indexOf(null);
    if (free >= 0) now[free] = pet;
  }

  void undo() {
    final i = now.lastIndexWhere((p) => p != null);
    if (i >= 0) now[i] = null;
  }

  bool guess() {
    if (over || !full) return false;
    past.add(now.cast<String>().toList());
    now = List.filled(spots, null);
    return true;
  }
}

// ---------- One long walk ----------

class WalkGame extends DayGame {
  static const maxSniffs = 3;
  final WalkPuzzle puzzle;

  /// Tiles walked so far, the pet on the last one.
  List<int> path;
  int sniffs = 0;

  /// The next tiles a sniff showed, still to be walked.
  List<int> scent = [];

  /// The walk before "Start again", to undo it.
  List<int>? old;

  /// Tried to go home with treats still left.
  bool early = false;

  WalkGame(super.day, this.puzzle, [Map<String, dynamic>? moves]) : path = [puzzle.start] {
    if (moves == null) return;
    _restore(() {
      final p = (moves['path'] as List).cast<int>().toList();
      if (p.isEmpty || p.first != puzzle.start || p.toSet().length != p.length) throw const FormatException();
      for (var i = 1; i < p.length; i++) {
        if (!near(p[i - 1], p[i]) || !puzzle.route.contains(p[i])) throw const FormatException();
      }
      path = p;
      sniffs = ((moves['sniffs'] as int?) ?? 0).clamp(0, maxSniffs);
      scent = ((moves['scent'] as List?) ?? const []).cast<int>().where((t) => puzzle.route.contains(t)).toList();
    }, () => path = [puzzle.start]);
  }

  static int col(int t) => t % WalkPuzzle.cols;
  static int row(int t) => t ~/ WalkPuzzle.cols;
  static bool near(int a, int b) => (col(a) - col(b)).abs() + (row(a) - row(b)).abs() == 1;

  @override
  GameId get id => GameId.walk;
  @override
  bool get started => path.length > 1 || sniffs > 0;
  @override
  bool get won => path.length == puzzle.route.length;
  @override
  String get note => won ? 'Every treat eaten' : '$eaten of ${puzzle.treats} treats eaten';
  @override
  String get score => switch (sniffs) { 0 => 'No sniffs needed', 1 => 'With 1 sniff', _ => 'With $sniffs sniffs' };
  @override
  Map<String, dynamic> get moves => {'path': path, 'sniffs': sniffs, 'scent': scent};

  int get at => path.last;
  int get eaten => min(puzzle.treats, path.length - 1);
  int get left => puzzle.treats - eaten;

  /// No way on without going home early.
  bool get stuck {
    if (won || left == 0) return false;
    return !puzzle.route.any((t) => near(t, at) && !path.contains(t) && t != puzzle.home);
  }

  void _put(List<int> p) {
    path = p;
    early = false;
    scent = scent.where((t) => !p.contains(t)).toList();
  }

  /// One tile on. False if that isn't allowed.
  bool step(int to) {
    if (won || !near(at, to) || path.contains(to) || !puzzle.route.contains(to)) return false;
    if (to == puzzle.home && left > 0) {
      early = true;
      return false;
    }
    _put([...path, to]);
    old = null;
    return true;
  }

  /// A tap on a tile: back to a paw print, or straight on to a tile in line.
  bool press(int t) {
    if (won) return false;
    final k = path.indexOf(t);
    if (k >= 0) {
      if (k == path.length - 1) return false;
      _put(path.sublist(0, k + 1));
      return true;
    }
    final d = col(t) == col(at)
        ? (t > at ? WalkPuzzle.cols : -WalkPuzzle.cols)
        : row(t) == row(at)
            ? (t > at ? 1 : -1)
            : 0;
    if (d == 0) return false;
    var moved = false;
    while (at != t && step(at + d)) {
      moved = true;
    }
    return moved || early;
  }

  /// The finger slid onto a tile: a step on, or one back.
  bool slide(int t) {
    if (won || t == at) return false;
    if (path.length > 1 && t == path[path.length - 2]) {
      _put(path.sublist(0, path.length - 1));
      return true;
    }
    final was = early;
    return step(t) || early != was;
  }

  /// Back to the start; a second tap brings the walk back.
  bool again() {
    final o = old;
    if (o != null) {
      _put(o);
      old = null;
      return true;
    }
    if (path.length < 2 || won) return false;
    old = path;
    scent = [];
    _put([puzzle.start]);
    return true;
  }

  /// Back to the last tile on the right route, then the next three shown.
  bool sniff() {
    if (sniffs >= maxSniffs || scent.isNotEmpty || won) return false;
    var k = 0;
    while (k < path.length && path[k] == puzzle.route[k]) {
      k++;
    }
    path = puzzle.route.sublist(0, k);
    scent = puzzle.route.sublist(k, min(k + 3, puzzle.route.length));
    old = null;
    early = false;
    sniffs++;
    return true;
  }
}

// ---------- Seating plan ----------

class SeatingGame extends DayGame {
  static const seats = 6, maxHelps = 2;
  final SeatingPuzzle puzzle;

  /// Pet -> seat, for those on the bus.
  final Map<String, int> where = {};

  /// Pets the driver has seated. They stay put.
  final List<String> belts = [];
  int tries = 0;

  /// "All aboard!" was tapped and nobody has moved since.
  bool checked = false;

  SeatingGame(super.day, this.puzzle, [Map<String, dynamic>? moves]) {
    if (moves == null) return;
    _restore(() {
      final w = (moves['where'] as Map).cast<String, int>();
      if (w.keys.any((p) => !puzzle.seats.contains(p)) || w.values.any((s) => s < 0 || s >= seats) || w.values.toSet().length != w.length) {
        throw const FormatException();
      }
      where.addAll(w);
      belts.addAll(((moves['belts'] as List?) ?? const []).cast<String>().where((p) => w[p] == puzzle.seats.indexOf(p)).take(maxHelps));
      tries = (moves['tries'] as int?) ?? 0;
      checked = ((moves['checked'] as bool?) ?? false) && w.length == seats;
    }, where.clear);
  }

  @override
  GameId get id => GameId.seating;
  @override
  bool get started => where.isNotEmpty || tries > 0;
  @override
  bool get won => checked && where.length == seats && puzzle.demands.every(happy);
  @override
  String get note => won ? 'Everyone’s happy' : '${where.length} of $seats seated';
  @override
  String get score {
    final t = tries == 1 ? 'First try' : '$tries tries';
    return belts.isEmpty ? t : '$t, ${belts.length} ${belts.length == 1 ? 'hint' : 'hints'}';
  }

  @override
  Map<String, dynamic> get moves => {'where': where, 'belts': belts, 'tries': tries, 'checked': checked};

  static bool _beside(int a, int b) => a ~/ 3 == b ~/ 3 && (a - b).abs() == 1;

  /// Is this demand met, with everyone where they are?
  bool happy(Demand d) {
    final s = where[d.pet];
    if (s == null) return false;
    final o = d.other == null ? null : where[d.other];
    if (d.other != null && o == null) return false;
    return switch (d.kind) {
      'window' => s % 3 != 1,
      'middle' => s % 3 == 1,
      'front' => s < 3,
      'back' => s >= 3,
      'driver' => s == 0,
      'door' => s == 2,
      'next' => _beside(s, o!),
      'notnext' => !_beside(s, o!),
      'behind' => s == o! + 3,
      'infront' => s == o! - 3,
      'otherrow' => s ~/ 3 != o! ~/ 3,
      _ => throw StateError('unknown demand ${d.kind}'),
    };
  }

  /// Who's complaining. Only once the bus is full and they've been asked.
  List<String> get cross => checked ? [for (final d in puzzle.demands) if (!happy(d)) d.pet] : const [];

  bool get full => where.length == seats;
  String? whoIn(int seat) => where.entries.where((e) => e.value == seat).map((e) => e.key).firstOrNull;

  void _place(String pet, int to) {
    final other = whoIn(to);
    final from = where[pet];
    if (other != null && other != pet) {
      if (from == null) {
        where.remove(other);
      } else {
        where[other] = from; // they swap
      }
    }
    where[pet] = to;
    checked = false;
  }

  bool seat(String pet, int to) {
    if (won || belts.contains(pet) || where[pet] == to) return false;
    final other = whoIn(to);
    if (other != null && belts.contains(other)) return false;
    _place(pet, to);
    return true;
  }

  bool leave(String pet) {
    if (won || belts.contains(pet) || where.remove(pet) == null) return false;
    checked = false;
    return true;
  }

  bool check() {
    if (!full || checked) return false;
    checked = true;
    tries++;
    return true;
  }

  /// The driver seats one pet for you: the last in the list who isn't in the
  /// right place yet. Returns who, or null if there's no help left.
  String? ask() {
    if (belts.length >= maxHelps || won) return null;
    final open = puzzle.demands.map((d) => d.pet).where((p) => !belts.contains(p)).toList();
    final pet = open.lastWhere((p) => where[p] != puzzle.seats.indexOf(p), orElse: () => open.last);
    _place(pet, puzzle.seats.indexOf(pet));
    belts.add(pet);
    return pet;
  }
}

// ---------- Chewed word ----------

class ChewedGame extends DayGame {
  static const maxBurps = 4;
  final ChewedPuzzle puzzle;

  /// Letters tried, in order.
  final List<String> said = [];

  ChewedGame(super.day, this.puzzle, [Map<String, dynamic>? moves]) {
    if (moves == null) return;
    _restore(() {
      for (final c in (moves['said'] as List).cast<String>()) {
        say(c);
      }
    }, said.clear);
  }

  @override
  GameId get id => GameId.chewed;
  @override
  bool get started => said.isNotEmpty;
  @override
  bool get won => puzzle.eaten.split('').every(said.contains);
  @override
  bool get lost => !won && burps >= maxBurps;
  @override
  String get note => won
      ? 'Word rescued'
      : lost
          ? 'Chewed to bits'
          : '$burps of $maxBurps burps used';
  @override
  String get score => lost ? 'Chewed to bits' : switch (burps) { 0 => 'No burps', 1 => 'With 1 burp', _ => 'With $burps burps' };
  @override
  Map<String, dynamic> get moves => {'said': said};

  /// Wrong letters so far.
  int get burps => said.where((c) => !puzzle.eaten.contains(c)).length;
  bool isEaten(String c) => puzzle.eaten.contains(c);

  /// In the word and never eaten: already showing.
  bool showing(String c) => puzzle.word.contains(c) && !isEaten(c);
  bool canSay(String c) => !over && c.length == 1 && c.compareTo('a') >= 0 && c.compareTo('z') <= 0 && !said.contains(c) && !showing(c);

  bool say(String c) {
    if (!canSay(c)) return false;
    said.add(c);
    return true;
  }
}
