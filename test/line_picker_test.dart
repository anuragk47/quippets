import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/lines.dart';
import 'package:quippets/core/models.dart';
import 'package:quippets/core/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Pet _pet(String id) {
  final f = Directory('assets/pets').listSync(recursive: true).whereType<File>().firstWhere((f) => f.path.endsWith('/$id.json'));
  return Pet.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>, 'test');
}

LineLibrary _lib({List<String>? quotes, List<String>? puns}) => LineLibrary(
      {
        Cat.quote: quotes ?? [for (var i = 0; i < 20; i++) 'Quote number $i'],
        Cat.pun: puns ?? [for (var i = 0; i < 40; i++) 'Pun number $i'],
      },
      const [],
      const [],
      const [],
      const [],
    );

Future<AppState> _state([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  return AppState.load();
}

/// Plain FNV-1a 32 (what lineId computes, written the textbook way).
String _fnv(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(36);
}

void main() {
  final cat = _pet('cat');
  const quotes = Says({Cat.quote});

  test('fingerprints ignore case, punctuation and spacing, not wording', () {
    expect(lineId('Ice ice, baby.'), lineId('ice  ice baby'));
    expect(lineId('Ice ice, baby.'), isNot(lineId('Ice ice, maybe.')));
    expect(lineId('Café au lait'), lineId('café au lait!'));
    // Pinned: changing the hash would reset everyone's history.
    expect(lineId('hello'), _fnv('hello'));
  });

  test('every line once before any comes back', () async {
    final s = await _state();
    final p = LinePicker(_lib(), s, rng: Random(1));
    final first = {for (var i = 0; i < 20; i++) p.next(cat, quotes, 'Cat').text};
    expect(first.length, 20);
  });

  test('after a full round, nothing from the last half round comes back', () async {
    final s = await _state();
    final p = LinePicker(_lib(), s, rng: Random(2));
    final shown = [for (var i = 0; i < 20; i++) p.next(cat, quotes, 'Cat').text];
    for (var i = 0; i < 40; i++) {
      final l = p.next(cat, quotes, 'Cat').text;
      expect(shown.sublist(shown.length - 10).contains(l), isFalse);
      shown.add(l);
    }
  });

  test('new lines from an update come first; moved lines keep their history', () async {
    final s = await _state();
    final old = [for (var i = 0; i < 10; i++) 'Quote number $i'];
    var p = LinePicker(_lib(quotes: old), s, rng: Random(3));
    final seen = {for (var i = 0; i < 6; i++) p.next(cat, quotes, 'Cat').text};
    // The update shuffles the file and adds three lines in the middle.
    final updated = [...old.reversed.take(5), 'New A', 'New B', 'New C', ...old.reversed.skip(5)];
    p = LinePicker(_lib(quotes: updated), s, rng: Random(4));
    final next = [for (var i = 0; i < 7; i++) p.next(cat, quotes, 'Cat').text];
    expect(next.take(7).toSet().intersection(seen), isEmpty);
    expect(next.toSet().containsAll({'New A', 'New B', 'New C'}), isTrue);
  });

  test('a pet\'s own puns mix in with the shared ones', () async {
    final s = await _state();
    final p = LinePicker(_lib(), s, rng: Random(5));
    final own = cat.puns.toSet();
    final lines = [for (var i = 0; i < 60; i++) p.next(cat, const Says({Cat.pun}), 'Cat').text];
    expect(lines.toSet().length, 60); // no repeats
    final mine = lines.where(own.contains).length;
    expect(mine, greaterThan(5));
    expect(mine, lessThan(50));
  });

  test('widget lines are set aside, and count as seen only when shown', () async {
    final s = await _state();
    final p = LinePicker(_lib(), s, rng: Random(6));
    final queued = [for (var i = 0; i < 5; i++) p.next(cat, quotes, 'Cat', reserve: true)];
    expect(s.seen, isEmpty);
    expect(queued.every((l) => l.id != null), isTrue);
    // The app doesn't show queued lines while it has others.
    final app = {for (var i = 0; i < 15; i++) p.next(cat, quotes, 'Cat').text};
    expect(app.intersection({for (final l in queued) l.text}), isEmpty);
    p.markSeen([queued[0].id!]);
    expect(s.seen.containsKey(queued[0].id), isTrue);
    // Queue thrown away: the unread ones are free again (and still unseen).
    p.setReserved({});
    final next = {for (var i = 0; i < 4; i++) p.next(cat, quotes, 'Cat').text};
    expect(next, {for (final l in queued.skip(1)) l.text});
  });

  test('a small pool all in the queue still goes round in turn', () async {
    final s = await _state();
    final p = LinePicker(_lib(), s, rng: Random(7));
    final n = cat.sounds.length;
    final q = [for (var i = 0; i < n * 4; i++) p.next(cat, const Says({Cat.sound}), 'Cat', reserve: true).text];
    expect(q.sublist(0, n).toSet().length, n); // all of them first
    for (var i = n; i < q.length; i++) {
      // then never one of the last half-round again
      expect(q.sublist(i - n ~/ 2, i).contains(q[i]), isFalse);
    }
  });

  test('old shuffle bags turn into seen lines', () async {
    final lib = _lib();
    // A quote bag of 20 with 5 left (15 drawn, the last one #7), and a bag
    // for a list that has since changed size (ignored).
    final s = await _state({
      'quippets.v1': jsonEncode({
        'adopted': ['cat'],
        'bags': {
          'quote': [0, 1, 2, 3, 4],
          'pun': [1, 2],
        },
        'bagN': {'quote': 20, 'pun': 39},
        'lastIdx': {'quote': 7},
      }),
    });
    final p = LinePicker(lib, s, rng: Random(8));
    final next = {for (var i = 0; i < 5; i++) p.next(cat, quotes, 'Cat').text};
    expect(next, {for (var i = 0; i < 5; i++) 'Quote number $i'});
    expect(s.bags, isEmpty);
    expect(s.seen[lineId('Quote number 7')], greaterThan(s.seen[lineId('Quote number 8')]!));
    expect(s.seen.containsKey(lineId('Pun number 0')), isFalse);
  });

  test('seen lines survive a backup', () async {
    final s = await _state();
    final p = LinePicker(_lib(), s, rng: Random(9));
    for (var i = 0; i < 3; i++) {
      p.next(cat, quotes, 'Cat');
    }
    final saved = s.exportJson();
    final t = await _state();
    t.importJson(saved);
    expect(t.seen, s.seen);
    expect(t.seenN, s.seenN);
  });

  test('the Quiz in Play shares its memory with the pets', () async {
    final s = await _state();
    final lib = LineLibrary({}, [], [], [], [for (var i = 0; i < 10; i++) ['Question $i?', 'Right $i', 'Wrong', 'Nope']]);
    final p = LinePicker(lib, s, rng: Random(8));
    const quiz = Says({Cat.quiz});
    final asked = <String>{};
    for (var i = 0; i < 5; i++) {
      final l = p.quiz();
      expect(l.options![l.correct], startsWith('Right'));
      asked.add(l.text);
      asked.add(p.next(cat, quiz, 'Cat').text);
    }
    expect(asked.length, 10); // none asked twice, whoever asked
    expect(s.lastCat, isEmpty); // and pets carry on as they were
  });

  test('a word that Chewed word is about to use is kept back', () async {
    final s = await _state();
    final words = [for (var i = 0; i < 6; i++) ['word$i', 'meaning']];
    final p = LinePicker(LineLibrary({}, [], words, [], []), s, rng: Random(9))..secretWords = (_) => {'word2'};
    final said = [for (var i = 0; i < 30; i++) p.next(cat, const Says({Cat.word}), 'Cat').text];
    expect(said.any((t) => t.startsWith('Word2')), isFalse);
  });

  test('games are saved, backed up and forgotten with everything else', () async {
    final s = await _state();
    s.saveGame('walk', {'day': 3, 'status': 'started', 'note': 'x', 'moves': {'path': [1, 2]}});
    s.learnGame('walk');
    final file = s.exportJson();
    final t = await _state();
    t.importJson(file);
    expect(t.games['walk']!['day'], 3);
    expect(t.knowsGame('walk'), isTrue);
    await t.reset();
    expect(t.games, isEmpty);
    expect(t.knowsGame('walk'), isFalse);
  });
}
