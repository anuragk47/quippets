import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/models.dart';
import 'package:quippets/stage/face.dart';

/// Every pet has a face, and every face can show every mood.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FaceGlyphs.load(jsonDecode(File('assets/pets/faces.json').readAsStringSync()) as Map<String, dynamic>);
  final files = Directory('assets/pets').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.json') && !f.path.endsWith('index.json') && !f.path.endsWith('faces.json'));

  test('glyph table has every mood', () {
    for (final m in [Mood.happy, Mood.sad, Mood.love, Mood.dizzy, Mood.asleep, Mood.lookL]) {
      expect(FaceGlyphs.moods.containsKey(m), isTrue, reason: m);
    }
  });

  for (final f in files) {
    test('face: ${f.path}', () {
      final pet = Pet.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>, 'test');
      final face = pet.face;
      expect(face, isNotNull);
      expect(face!.eyes, isNotEmpty);
      for (final mood in [Mood.neutral, ...FaceGlyphs.moods.keys]) {
        final spec = (FaceGlyphs.moods[mood] as Map?) ?? const {};
        final names = spec['eyes'] ?? 'open';
        for (final e in face.eyes) {
          for (final n in names is String ? [names] : (names as List).cast<String>()) {
            expect(FaceGlyphs.eye(e.cls, n), isNotNull, reason: '${pet.id} ${e.cls}.$n');
          }
        }
        final mn = spec['mouth'] as String?;
        if (face.mouth != null && !face.mouth!.beak && mn != null) {
          expect(FaceGlyphs.mouth(face.mouth!.w, mn), isNotNull, reason: '${pet.id} mouth ${face.mouth!.w}.$mn');
        }
        face.record(mood, 10, 0).dispose();
        moodMotion(mood, 400);
      }
    });
  }
}
