import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<String> _lines(String name) => File('assets/lines/$name.txt')
    .readAsLinesSync()
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty && !l.startsWith('#'))
    .toList();

void main() {
  test('every category has plenty of copy and no duplicates', () {
    const minimums = {
      'pun': 300, 'fortune': 300, 'quote': 250, 'pep': 250, 'roast': 200,
      'take': 300, 'cheesy': 250, 'fact': 250, 'riddle': 250, 'word': 366, 'day': 300,
      'office': 250, 'rap': 250, 'quiz': 250,
    };
    minimums.forEach((name, min) {
      final l = _lines(name);
      expect(l.length, greaterThanOrEqualTo(min), reason: name);
      expect(l.toSet().length, l.length, reason: '$name has duplicate lines');
    });
  });

  test('riddles, words and dates are well formed', () {
    for (final r in _lines('riddle')) {
      expect(r.split('||').length, 2, reason: r);
    }
    for (final w in _lines('word')) {
      expect(w.contains('|'), isTrue, reason: w);
    }
    for (final d in _lines('day')) {
      final p = d.split('|').map((s) => s.trim()).toList();
      expect(p.length, greaterThanOrEqualTo(3), reason: d);
      final md = p[0].split('-').map(int.parse).toList();
      final date = DateTime(2001, md[0], md[1]);
      expect(date.month == md[0] && date.day == md[1], isTrue, reason: d);
      expect(int.tryParse(p[1]), isNotNull, reason: d);
    }
  });

  test('quiz questions have one right answer, two wrong ones, all short', () {
    final questions = <String>{};
    for (final q in _lines('quiz')) {
      final p = q.split('||').map((s) => s.trim()).toList();
      expect(p.length, 4, reason: q);
      expect(p.every((s) => s.isNotEmpty), isTrue, reason: q);
      expect(p.sublist(1).map((s) => s.toLowerCase()).toSet().length, 3, reason: 'options repeat: $q');
      for (final o in p.sublist(1)) {
        expect(o.length, lessThanOrEqualTo(26), reason: 'option too long for a button: $q');
      }
      expect(p[0].length, lessThanOrEqualTo(90), reason: q);
      expect(questions.add(p[0]), isTrue, reason: 'asked twice: ${p[0]}');
    }
  });

  test('every week of the year has plenty of history', () {
    final doys = _lines('day').map((d) {
      final md = d.split('|').first.trim().split('-').map(int.parse).toList();
      return DateTime(2001, md[0], md[1]).difference(DateTime(2001, 1, 1)).inDays;
    }).toList();
    for (var day = 0; day < 365; day++) {
      final n = doys.where((e) {
        final raw = (e - day).abs();
        return (raw < 365 - raw ? raw : 365 - raw) <= 7;
      }).length;
      expect(n, greaterThanOrEqualTo(6), reason: 'day $day of the year');
    }
  });

  test('roasts, office memes and rap verses only use known tokens', () {
    final token = RegExp(r'\{(\w+)\}');
    for (final r in [..._lines('roast'), ..._lines('office'), ..._lines('rap')]) {
      for (final m in token.allMatches(r)) {
        expect(['boops', 'total', 'pet'], contains(m.group(1)), reason: r);
      }
    }
  });

  test('rap verses are two lines, office memes are one', () {
    for (final r in _lines('rap')) {
      expect(r.split(' / ').length, 2, reason: r);
    }
    for (final o in _lines('office')) {
      expect(o.contains(' / '), isFalse, reason: o);
    }
  });

  test('new kinds of lines stay short enough for the bubble', () {
    for (final l in [..._lines('office'), ..._lines('rap')]) {
      expect(l.length, lessThanOrEqualTo(110), reason: l);
    }
  });

  test('every pet has its own puns, sounds, hellos and byes', () {
    final index = jsonDecode(File('assets/pets/index.json').readAsStringSync()) as Map<String, dynamic>;
    for (final c in index['collections'] as List) {
      for (final path in (c['pets'] as List).cast<String>()) {
        final pet = jsonDecode(File('assets/pets/$path').readAsStringSync()) as Map<String, dynamic>;
        final puns = (pet['puns'] as List).cast<String>();
        expect(puns.length, greaterThanOrEqualTo(25), reason: path);
        expect(puns.toSet().length, puns.length, reason: '$path has duplicate puns');
        expect((pet['sounds'] as List? ?? const []).length, greaterThanOrEqualTo(4), reason: path);
        expect((pet['hellos'] as List? ?? const []).length, greaterThanOrEqualTo(5), reason: path);
        expect((pet['byes'] as List? ?? const []).length, greaterThanOrEqualTo(5), reason: path);
      }
    }
  });
}
