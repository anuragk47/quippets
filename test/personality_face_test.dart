import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quippets/core/lines.dart';
import 'package:quippets/core/models.dart';
import 'package:quippets/stage/face.dart';
import 'package:quippets/ui/personality_face.dart';

/// Every pet in every personality's look (face + what it wears). Checks the
/// accessories land inside the drawing box, and with SHARE_SHOTS=<dir> set
/// writes a contact sheet there (the branch preview pushes it to ci/preview).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FaceGlyphs.load(jsonDecode(File('assets/pets/faces.json').readAsStringSync()) as Map<String, dynamic>);
  final pets = Directory('assets/pets')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.json') && !f.path.endsWith('index.json') && !f.path.endsWith('faces.json'))
      .map((f) => Pet.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>, 'test'))
      .toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  const newMoods = [Mood.laugh, Mood.cool, Mood.mischief, Mood.sassy, Mood.cheeky, Mood.shy, Mood.nervous, Mood.idea];
  final looks = [
    (mood: Mood.dizzy, wear: null as String?),
    for (final p in personalities) (mood: p.mood, wear: p.wear),
  ];

  test('every personality has a real mood', () {
    for (final p in personalities) {
      expect(FaceGlyphs.moods.containsKey(p.mood), isTrue, reason: p.name);
    }
  });

  test('accessories stay inside the 24×24-cell box for every pet', () {
    for (final pet in pets) {
      for (final l in looks) {
        for (final px in wearPixels(pet, l.wear)) {
          // Sprite sits at cells (4, 5) in the box; pixels are half cells.
          final bx = px.x + 8, by = px.y + 10;
          expect(bx >= 0 && bx < 48 && by >= 0 && by < 48, isTrue, reason: '${pet.id} ${l.wear} (${px.x}, ${px.y})');
        }
      }
      for (final wear in ['shades_chain', 'glasses', 'party_hat', 'sparkles', 'badge']) {
        expect(wearPixels(pet, wear), isNotEmpty, reason: '${pet.id} $wear');
      }
    }
  });

  test('every accessory stays near the pet and fits (almost) every pet', () {
    for (final wear in Wear.all) {
      var fits = 0;
      for (final pet in pets) {
        final px = wearPixels(pet, wear);
        if (px.isNotEmpty) fits++;
        // On the stage there's room above the pet for a tall hat.
        for (final p in px) {
          expect(p.x >= -8 && p.x < 40 && p.y >= -16 && p.y < 38, isTrue, reason: '${pet.id} $wear (${p.x}, ${p.y})');
        }
      }
      // Headphones need a face seen from the front; everything else fits all.
      expect(fits, wear == Wear.headphones ? greaterThan(pets.length ~/ 2) : pets.length, reason: wear);
    }
  });

  test('the new reaction faces are real moods', () {
    for (final m in newMoods) {
      expect(FaceGlyphs.moods.containsKey(m), isTrue, reason: m);
      expect(moodMotion(m, 300), isNotNull);
    }
  });

  Future<void> sheet(String name, List<({String mood, String? wear})> cols) async {
    const box = 96.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final w = box * cols.length, h = box * pets.length;
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF241E38));
    for (var i = 0; i < pets.length; i++) {
      for (var j = 0; j < cols.length; j++) {
        c.save();
        c.translate(j * box, i * box);
        paintPersonalityFace(c, const Size(box, box), pets[i], cols[j].mood, cols[j].wear);
        c.restore();
      }
    }
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    expect(png, isNotNull);
    final out = Platform.environment['SHARE_SHOTS'];
    if (out != null) {
      Directory(out).createSync(recursive: true);
      File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    }
  }

  test('accessory sheet', () => sheet('wear-sheet', [for (final w in Wear.all) (mood: Mood.neutral, wear: w)]));
  test('new faces sheet', () => sheet('mood-sheet', [for (final m in newMoods) (mood: m, wear: null)]));

  test('contact sheet', () async {
    const box = 96.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final w = box * looks.length, h = box * pets.length;
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF241E38));
    for (var i = 0; i < pets.length; i++) {
      for (var j = 0; j < looks.length; j++) {
        c.save();
        c.translate(j * box, i * box);
        paintPersonalityFace(c, const Size(box, box), pets[i], looks[j].mood, looks[j].wear);
        c.restore();
      }
    }
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    expect(png, isNotNull);
    final out = Platform.environment['SHARE_SHOTS'];
    if (out != null) {
      Directory(out).createSync(recursive: true);
      File('$out/personality-faces.png').writeAsBytesSync(png!.buffer.asUint8List());
    }
  });
}
