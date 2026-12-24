import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/games/day.dart';
import 'package:quippets/games/packs.dart';
import 'package:quippets/games/rules.dart';
import 'package:quippets/games/today.dart';

Packs _packs() {
  List<String> f(String n) => Packs.lines(File('assets/games/$n.txt').readAsStringSync());
  return Packs(lineup: f('lineup'), walk: f('walk'), seating: f('seating'), chewed: f('chewed'));
}

/// Saves and reopens a game, the way closing the app does.
T reopen<T extends DayGame>(T g, T Function(Map<String, dynamic>? moves) make) => make(movesOf(g.toJson(), g.day));

void main() {
  final packs = _packs();

  group('days', () {
    test('count calendar dates, whatever the clock does', () {
      expect(GameDay.numberOf(DateTime(2026, 12, 24, 0, 0, 1)), 1);
      expect(GameDay.numberOf(DateTime(2026, 12, 24, 23, 59, 59)), 1);
      expect(GameDay.numberOf(DateTime(2026, 12, 25)), 2);
      expect(GameDay.numberOf(DateTime(2027, 1, 1)), 9);
      expect(GameDay.numberOf(DateTime(2028, 2, 29)), GameDay.numberOf(DateTime(2028, 2, 28)) + 1);
      expect(GameDay.numberOf(DateTime(2028, 3, 1)), GameDay.numberOf(DateTime(2028, 2, 28)) + 2);
      // Every date for eight years is one more than the day before, including
      // the days clocks change.
      var last = 0;
      for (var i = 0; i < 2930; i++) {
        final n = GameDay.numberOf(DateTime(2026, 12, 24 + i, 12));
        expect(n, last + 1);
        last = n;
      }
    });

    test('the list starts again after the last puzzle', () {
      expect(GameDay.row(1, 2920), 0);
      expect(GameDay.row(2920, 2920), 2919);
      expect(GameDay.row(2921, 2920), 0);
      expect(GameDay.row(0, 2920), 2919); // a phone set to an old date
    });

    test('the address can only pick a day on a developer\'s own computer', () {
      expect(GameDay.asked(Uri.parse('http://localhost:8080/?day=5')), 5);
      expect(GameDay.asked(Uri.parse('http://127.0.0.1:8080/?time=day&day=12')), 12);
      expect(GameDay.asked(Uri.parse('https://anuragk47.github.io/quippets/?day=5')), null);
      expect(GameDay.asked(Uri.parse('http://localhost:8080/')), null);
    });

    test('midnight and labels', () {
      expect(GameDay.untilMidnight(DateTime(2026, 12, 31, 23, 59)), const Duration(minutes: 1));
      expect(GameDay.label(1), '24 Dec');
      expect(GameDay.label(9), '1 Jan');
    });
  });

  test('the same date gives the same puzzles everywhere', () {
    // If this fails, a day that may have been played has changed.
    expect(packs.chewedOn(1).word, 'flannel');
    expect(packs.chewedOn(2).word, 'courteous');
    expect(packs.lineupOn(1).hidden, ['duck', 'pig', 'cow', 'lobster']);
    expect(packs.walkOn(1).start, 5);
    expect(packs.seatingOn(1).seats, ['frog', 'penguin', 'jellyfish', 'snail', 'dog', 'alien']);
    for (final l in [packs.lineup, packs.walk, packs.seating, packs.chewed]) {
      expect(l.length, 2920);
      expect(l.toSet().length, l.length);
    }
  });

  group('Secret line-up', () {
    LineupGame make([Map<String, dynamic>? m]) => LineupGame(1, packs.lineupOn(1), m);
    void guess(LineupGame g, List<String> pets) {
      pets.forEach(g.pick);
      expect(g.guess(), isTrue);
    }

    test('clues, a win and picking up where you left off', () {
      var g = make();
      final h = g.puzzle.hidden, out = g.puzzle.pets.where((p) => !h.contains(p)).toList();
      expect(g.status, GameStatus.fresh);
      expect(g.guess(), isFalse); // not full
      g.pick(h[0]);
      expect(g.status, GameStatus.started);
      g.pick(h[0]); // takes it out again
      expect(g.now, everyElement(isNull));
      guess(g, [h[0], h[2], out[0], out[1]]);
      expect(g.cluesFor(g.past.last), [Clue.right, Clue.near, Clue.no, Clue.no]);
      expect(g.known()[h[2]], Clue.near);
      expect(g.found(), [h[0], null, null, null]);
      g.pick(h[1]);
      g = reopen(g, make);
      expect((g.past.length, g.now.first), (1, h[1]));
      g.undo();
      guess(g, h);
      expect(g.status, GameStatus.solved);
      expect(g.note, 'Solved in 2 tries');
      g.pick(out[0]);
      expect(g.now, everyElement(isNull)); // it's over
    });

    test('five wrong guesses and they get away', () {
      final g = make();
      final h = g.puzzle.hidden;
      for (var i = 0; i < LineupGame.tries; i++) {
        guess(g, [h[1], h[0], h[3], h[2]]);
      }
      expect(g.status, GameStatus.lost);
    });
  });

  group('One long walk', () {
    WalkGame make([Map<String, dynamic>? m]) => WalkGame(1, packs.walkOn(1), m);

    test('the route wins, and home waits for every treat', () {
      var g = make();
      final r = g.puzzle.route;
      expect(r.length, 36);
      for (final t in r.skip(1).take(20)) {
        expect(g.step(t), isTrue);
      }
      g = reopen(g, make);
      expect(g.eaten, 20);
      for (final t in r.skip(21)) {
        expect(g.won, isFalse);
        expect(g.slide(t), isTrue);
      }
      expect(g.status, GameStatus.solved);
      expect(g.score, 'No sniffs needed');
      expect(g.press(r[3]), isFalse); // it's over
    });

    test('sliding back, tapping a print, starting again and sniffing', () {
      final g = make();
      final r = g.puzzle.route;
      r.skip(1).take(8).forEach(g.step);
      expect(g.slide(r[7]), isTrue); // one back
      expect(g.path.length, 8);
      expect(g.press(r[3]), isTrue);
      expect(g.path.length, 4);
      expect(g.again(), isTrue);
      expect(g.path, [r.first]);
      expect(g.again(), isTrue); // undo
      expect(g.path.length, 4);
      expect(g.sniff(), isTrue);
      expect(g.scent, r.sublist(4, 7));
      expect(g.sniff(), isFalse); // one at a time
      for (var n = 0; n < 2; n++) {
        for (final t in [...g.scent]) {
          g.step(t);
        }
        expect(g.sniff(), isTrue);
      }
      for (final t in [...g.scent]) {
        g.step(t);
      }
      expect(g.sniff(), isFalse); // three is all you get
    });

    test('no random fumbling breaks it', () {
      final rng = Random(4);
      for (var day = 1; day <= 40; day++) {
        var g = WalkGame(day, packs.walkOn(day));
        for (var i = 0; i < 400; i++) {
          final t = rng.nextInt(WalkPuzzle.tiles);
          switch (rng.nextInt(12)) {
            case 0:
              g.again();
            case 1:
              g.sniff();
            case 2:
              g = reopen(g, (m) => WalkGame(day, packs.walkOn(day), m));
            case < 6:
              g.press(t);
            default:
              g.slide(t);
          }
          expect(g.path.first, g.puzzle.start);
          expect(g.path.toSet().length, g.path.length);
          for (var k = 1; k < g.path.length; k++) {
            expect(WalkGame.near(g.path[k - 1], g.path[k]), isTrue);
          }
          if (g.path.contains(g.puzzle.home)) expect(g.won, isTrue);
        }
      }
    });
  });

  group('Seating plan', () {
    SeatingGame make([Map<String, dynamic>? m]) => SeatingGame(1, packs.seatingOn(1), m);

    test('the answer keeps everyone happy, on every day', () {
      for (var day = 1; day <= packs.seating.length; day++) {
        final g = SeatingGame(day, packs.seatingOn(day));
        for (final (i, p) in g.puzzle.seats.indexed) {
          g.seat(p, i);
        }
        expect(g.check(), isTrue);
        expect(g.won, isTrue, reason: 'day $day');
      }
    });

    test('swapping, complaints, help and picking up again', () {
      var g = make();
      final s = g.puzzle.seats;
      expect(g.check(), isFalse);
      for (var i = 0; i < 6; i++) {
        g.seat(s[i], (i + 1) % 6);
      }
      expect(g.cross, isEmpty); // nobody complains before being asked
      expect(g.check(), isTrue);
      expect(g.won, isFalse);
      expect(g.cross, isNotEmpty);
      g = reopen(g, make);
      expect((g.checked, g.tries), (true, 1));
      final a = g.where[s[0]]!, b = g.where[s[1]]!;
      expect(g.seat(s[0], b), isTrue);
      expect((g.where[s[0]], g.where[s[1]]), (b, a)); // they swapped
      expect(g.checked, isFalse);
      final helped = g.ask()!;
      expect(g.where[helped], s.indexOf(helped));
      expect(g.leave(helped), isFalse); // belted in
      expect(g.ask(), isNotNull);
      expect(g.ask(), isNull);
      for (var i = 0; i < 6; i++) {
        g.seat(s[i], i);
      }
      expect(g.check(), isTrue);
      expect(g.status, GameStatus.solved);
      expect(g.score, '2 tries, 2 hints');
    });
  });

  group('Chewed word', () {
    ChewedGame make([Map<String, dynamic>? m]) => ChewedGame(1, packs.chewedOn(1), m);

    test('right letters win, four burps lose', () {
      var g = make(); // flannel, without a, e and f
      expect(g.puzzle.eaten, 'aef');
      expect(g.say('l'), isFalse); // already showing
      expect(g.say('a'), isTrue);
      expect(g.say('a'), isFalse);
      expect(g.say('z'), isTrue);
      expect(g.say('!'), isFalse);
      g = reopen(g, make);
      expect(g.said, ['a', 'z']);
      expect(g.burps, 1);
      g.say('e');
      g.say('f');
      expect(g.status, GameStatus.solved);
      expect(g.score, 'With 1 burp');

      final l = make();
      'zxqj'.split('').forEach(l.say);
      expect(l.status, GameStatus.lost);
      expect(l.say('a'), isFalse);
    });
  });

  test('a save from another day, or a damaged one, starts afresh', () {
    final g = ChewedGame(1, packs.chewedOn(1))..say('a');
    expect(movesOf(g.toJson(), 2), isNull);
    expect(LineupGame(1, packs.lineupOn(1), {'past': 'nonsense'}).started, isFalse);
    expect(WalkGame(1, packs.walkOn(1), {'path': [0, 9, 3]}).started, isFalse);
    expect(SeatingGame(1, packs.seatingOn(1), {'where': {'unicorn': 2}}).started, isFalse);
    expect(ChewedGame(1, packs.chewedOn(1), {'said': 4}).started, isFalse);
  });

  group('the Play tile and sheet say', () {
    Map<String, Map<String, dynamic>> saved(Map<GameId, GameStatus> s, {int day = 5}) => {
          for (final e in s.entries) e.key.name: {'day': day, 'status': e.value.name, 'note': 'x', 'moves': {}},
        };
    (String, String, String) says(Map<GameId, GameStatus> s, {int day = 5}) {
      final t = PlayToday.of(saved(s, day: day), 5);
      return (t.tileLabel, t.tileValue, t.heading);
    }

    const a = GameId.lineup, b = GameId.walk, c = GameId.seating, d = GameId.chewed;
    test('how today is going', () {
      expect(says({}), ('Play', '4 new', '4 new today'));
      expect(says({a: GameStatus.solved, b: GameStatus.solved}, day: 4), ('Play', '4 new', '4 new today')); // yesterday's
      expect(says({a: GameStatus.started}), ('Play', '4 new', '0 of 4 solved'));
      expect(says({a: GameStatus.solved, b: GameStatus.started}), ('Play', '3 new', '1 of 4 solved'));
      expect(says({a: GameStatus.lost, b: GameStatus.solved}), ('Play', '2 new', '2 of 4 done'));
      expect(says({for (final g in GameId.values) g: GameStatus.solved}), ('All solved', 'Quiz time', 'All solved for today'));
      expect(says({a: GameStatus.lost, b: GameStatus.solved, c: GameStatus.solved, d: GameStatus.solved}), ('All done', 'Quiz time', 'All done for today'));
    });
  });
}
