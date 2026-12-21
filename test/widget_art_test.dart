import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quippets/core/models.dart';
import 'package:quippets/core/widget_art.dart';
import 'package:quippets/stage/face.dart';
import 'package:quippets/stage/wear.dart';

Pet _pet(String id) {
  final f = Directory('assets/pets').listSync(recursive: true).whereType<File>().firstWhere((f) => f.path.endsWith('/$id.json'));
  return Pet.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>, 'test');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    FaceGlyphs.load(jsonDecode(File('assets/pets/faces.json').readAsStringSync()) as Map<String, dynamic>);
  });

  test('widget pictures stand the pet on its feet where widgets expect', () async {
    for (final id in ['cat', 'owl', 'fish', 'snowman']) {
      final pet = _pet(id);
      final png = await WidgetArt.render(pet, Mood.neutral, null);
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(png!));
      final img = (await codec.getNextFrame()).image;
      expect(img.width, (WidgetArt.w * WidgetArt.cell).toInt());
      final data = (await img.toByteData())!;
      var bottom = -1, left = 1 << 30, right = -1;
      for (var y = 0; y < img.height; y++) {
        for (var x = 0; x < img.width; x++) {
          if (data.getUint8((y * img.width + x) * 4 + 3) > 0) {
            if (y > bottom) bottom = y;
            if (x < left) left = x;
            if (x > right) right = x;
          }
        }
      }
      // The sprite's bottom row is the feet line (its lowest cell may be a
      // row or two above it, and the pose can shift it a little).
      expect(bottom, lessThanOrEqualTo((WidgetArt.feetY * WidgetArt.cell).toInt() + 2), reason: id);
      expect(bottom, greaterThan(((WidgetArt.feetY - 3) * WidgetArt.cell).toInt()), reason: id);
      expect(left, greaterThan(0), reason: id);
      expect(right, lessThan(img.width - 1), reason: id);
    }
  });

  test('widget picture sheet', () async {
    const poses = [
      (Mood.neutral, null), (Mood.asleep, Wear.nightcap), (Mood.bored, null), (Mood.sleepy, Wear.nightcap),
      (Mood.dizzy, null), (Mood.cool, Wear.shadesChain), (Mood.laugh, Wear.partyHat), (Mood.curious, Wear.wizardHat),
    ];
    final pets = [for (final id in const ['cat', 'owl', 'fish', 'penguin']) _pet(id)];
    const cw = WidgetArt.w * WidgetArt.cell, ch = WidgetArt.h * WidgetArt.cell;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawRect(Rect.fromLTWH(0, 0, cw * poses.length, ch * pets.length), Paint()..color = const Color(0xFF3A6B8C));
    for (var i = 0; i < pets.length; i++) {
      for (var j = 0; j < poses.length; j++) {
        final png = await WidgetArt.render(pets[i], poses[j].$1, poses[j].$2);
        final img = (await (await ui.instantiateImageCodec(Uint8List.fromList(png!))).getNextFrame()).image;
        c.drawImage(img, Offset(j * cw, i * ch), Paint());
        // The feet point widgets line up with.
        c.drawRect(Rect.fromCenter(center: Offset(j * cw + WidgetArt.feetX * WidgetArt.cell, i * ch + WidgetArt.feetY * WidgetArt.cell), width: 6, height: 6),
            Paint()..color = const Color(0xFFFF0000));
      }
    }
    final out = Platform.environment['SHARE_SHOTS'];
    final img = await rec.endRecording().toImage((cw * poses.length).toInt(), (ch * pets.length).toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    if (out != null) {
      Directory(out).createSync(recursive: true);
      File('$out/widget-art.png').writeAsBytesSync(png!.buffer.asUint8List());
    }
  });
}
