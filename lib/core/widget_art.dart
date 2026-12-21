import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../stage/face.dart';
import '../stage/pet_stage.dart' show paintPetPose;
import '../stage/wear.dart';
import 'models.dart';
import 'widget_bridge.dart';

/// Pictures of each pet on a home-screen widget, in every face and
/// accessory its queued lines will show, drawn by the app's own painter so
/// widgets look exactly like the pet page. Widgets load them from
/// [WidgetBridge.artDir]: `<pet>/<face>__<wear or none>.png`.
///
/// Each picture is [w] × [h] sprite cells of [cell] px, with the pet's feet
/// at ([feetX], [feetY]) cells; widgets scale it so a cell matches theirs
/// (Android WidgetRenderer, iOS WideWidgetView).
class WidgetArt {
  static const cell = 8.0;
  static const w = 26, h = 30;
  static const feetX = 13.0, feetY = 27.0;

  /// Bump to redraw every picture (when faces or accessories change).
  static const version = '3';

  /// Poses every widget pet always has: idle, asleep, bored, just woken,
  /// dizzy after five fast taps.
  static const always = [
    (Mood.neutral, null),
    (Mood.asleep, Wear.nightcap),
    (Mood.bored, null),
    (Mood.sleepy, Wear.nightcap),
    (Mood.dizzy, null),
  ];

  static String file(String mood, String? wear) => '${mood}__${wear ?? 'none'}.png';

  static bool _running = false;

  /// Draws whatever's missing for [poses] (pet id → faces and accessories),
  /// one small picture at a time so it never holds up the app. True if it
  /// drew any.
  static Future<bool> update(Map<String, Set<(String, String?)>> poses, Pet? Function(String) petById) async {
    if (!WidgetBridge.supported || _running || poses.isEmpty) return false;
    _running = true;
    var drew = false;
    try {
      final dir = await WidgetBridge.artDir();
      if (dir == null) return false;
      final root = Directory(dir);
      final stamp = File('$dir/version');
      if (!root.existsSync() || !stamp.existsSync() || stamp.readAsStringSync() != version) {
        if (root.existsSync()) root.deleteSync(recursive: true);
        root.createSync(recursive: true);
        stamp.writeAsStringSync(version);
      }
      for (final e in poses.entries) {
        final pet = petById(e.key);
        if (pet == null) continue;
        final petDir = Directory('$dir/${pet.id}')..createSync(recursive: true);
        for (final (mood, wear) in {...always, ...e.value}) {
          final f = File('${petDir.path}/${file(mood, wear)}');
          if (f.existsSync()) continue;
          final png = await render(pet, mood, wear);
          if (png != null) {
            // Written under another name first, so a widget never reads half a file.
            final tmp = File('${f.path}.tmp')..writeAsBytesSync(png);
            tmp.renameSync(f.path);
            drew = true;
          }
        }
      }
    } catch (_) {
      // Widgets fall back to their own drawing; try again next sync.
    } finally {
      _running = false;
    }
    return drew;
  }

  /// One pose as a PNG.
  static Future<List<int>?> render(Pet pet, String mood, String? wear) async {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    paintPetPose(c, pet, cell, const Offset(feetX * cell, feetY * cell), mood, wear: wear);
    final img = await rec.endRecording().toImage((w * cell).toInt(), (h * cell).toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data?.buffer.asUint8List();
  }
}
