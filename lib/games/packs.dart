import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'day.dart';

/// The ready-made puzzles in assets/games/*.txt, one line per day. They're
/// files rather than made on the phone so that everyone gets the same puzzle:
/// random numbers can differ between the web and phones. tools/check_games.py
/// proves each one can be solved, and that none repeats.
class Packs {
  final List<String> lineup, walk, seating, chewed;
  Packs({required this.lineup, required this.walk, required this.seating, required this.chewed});

  static Packs? _packs;
  static final Map<String, Future<List<String>>> _files = {};

  /// Loaded the first time Play opens, so they never slow a pet's page down.
  static Future<Packs> load() async {
    final all = await Future.wait([for (final n in const ['lineup', 'walk', 'seating', 'chewed']) _read(n)]);
    return _packs ??= Packs(lineup: all[0], walk: all[1], seating: all[2], chewed: all[3]);
  }

  /// Null until [load] has finished once.
  static Packs? get now => _packs;

  static List<String>? _words;

  /// Chewed word's list alone, so pets don't give away a coming answer.
  static Future<void> loadWords() async {
    try {
      _words ??= [for (final l in await _read('chewed')) l.split('|').first.trim()];
    } catch (_) {
      // Not worth stopping for: a pet might say a word that's coming up.
    }
  }

  /// The answers for today and the [days] after it.
  static Set<String> answersAhead(int days) {
    final w = _words;
    if (w == null || w.isEmpty) return const {};
    final today = GameDay.today();
    return {for (var d = 0; d <= days; d++) w[GameDay.row(today + d, w.length)]};
  }

  static Future<List<String>> _read(String name) => _files[name] ??= _fetch(name);

  static Future<List<String>> _fetch(String name) async {
    try {
      final data = await rootBundle.load('assets/games/$name.txt');
      return lines(utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)));
    } catch (_) {
      _files.remove(name); // e.g. offline on the web: try again next time
      rethrow;
    }
  }

  static List<String> lines(String text) => [
        for (final l in text.split('\n'))
          if (l.trim().isNotEmpty && !l.startsWith('#')) l.trim(),
      ];

  LineupPuzzle lineupOn(int day) => LineupPuzzle.parse(lineup[GameDay.row(day, lineup.length)]);
  WalkPuzzle walkOn(int day) => WalkPuzzle.parse(walk[GameDay.row(day, walk.length)]);
  SeatingPuzzle seatingOn(int day) => SeatingPuzzle.parse(seating[GameDay.row(day, seating.length)]);
  ChewedPuzzle chewedOn(int day) => ChewedPuzzle.parse(chewed[GameDay.row(day, chewed.length)]);
}

/// Eight pets, four of them hiding, left to right.
class LineupPuzzle {
  final List<String> pets, hidden;
  const LineupPuzzle(this.pets, this.hidden);

  factory LineupPuzzle.parse(String line) {
    final p = line.split('|');
    return LineupPuzzle(p[0].trim().split(' '), p[1].trim().split(' '));
  }
}

/// A garden of [cols] by [rows] tiles, with the one route that visits every
/// free tile. Tiles off the route are the obstacles.
class WalkPuzzle {
  static const cols = 6, rows = 7, tiles = cols * rows;
  final List<int> route;
  const WalkPuzzle(this.route);

  factory WalkPuzzle.parse(String line) {
    final p = line.split(' ');
    final route = [int.parse(p[0])];
    for (final m in p[1].split('')) {
      route.add(route.last + switch (m) { 'R' => 1, 'L' => -1, 'D' => cols, _ => -cols });
    }
    return WalkPuzzle(route);
  }

  int get start => route.first;
  int get home => route.last;

  /// Every tile but the start and home has a treat.
  int get treats => route.length - 2;

  /// What stands on a blocked tile, or null.
  String? blockAt(int tile) {
    if (route.contains(tile)) return null;
    var n = 0;
    for (var i = 0; i < tile; i++) {
      if (!route.contains(i)) n++;
    }
    return const ['bush', 'pond', 'rock'][n % 3];
  }
}

/// One passenger's demand, about a seat ([other] null) or another passenger.
class Demand {
  final String pet, kind;
  final String? other;
  const Demand(this.pet, this.kind, [this.other]);
}

/// Seats 0 to 2 are the front row, 3 to 5 the back row behind them. The
/// driver is front left, the door front right.
class SeatingPuzzle {
  /// Who sits where when everyone's happy.
  final List<String> seats;
  final List<Demand> demands;
  const SeatingPuzzle(this.seats, this.demands);

  factory SeatingPuzzle.parse(String line) {
    final p = line.split('|');
    return SeatingPuzzle(p[0].trim().split(' '), [
      for (final d in p[1].trim().split(', ').map((d) => d.split(' '))) Demand(d[0], d[1], d.length > 2 ? d[2] : null),
    ]);
  }
}

class ChewedPuzzle {
  final String word, clue;

  /// The letters the pet ate. Every copy of each is gone.
  final String eaten;
  const ChewedPuzzle(this.word, this.clue, this.eaten);

  factory ChewedPuzzle.parse(String line) {
    final p = line.split('|').map((s) => s.trim()).toList();
    return ChewedPuzzle(p[0], p[1], p[2]);
  }
}
