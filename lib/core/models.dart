import 'package:material_ui/material_ui.dart';

import '../stage/face.dart';
import 'tokens.dart';

class PixelCell {
  final int x;
  final int y;
  final Color color;
  const PixelCell(this.x, this.y, this.color);
}

/// One creature. Everything comes from assets/pets/<collection>/<id>.json,
/// so adding a pet is adding a file (see README).
class Pet {
  final String id;
  final String name;
  final String habitat;
  final List<String> moves;
  final String particles;
  final String sound;
  final String soundLine;
  final String hello;
  final List<String> hellos; // said when picked: hello first, then variants
  final List<String> byes; // said when un-picked
  final List<String> sounds; // soundLine first, then variants
  final List<String> puns;
  final List<String> facts;
  final String collectionId;
  final bool isNew;
  final List<PixelCell> cells;
  final int gridW;
  final int gridH;

  /// Eyes, mouth and how it shows feelings (null = no face rig).
  final PetFace? face;

  Pet({
    required this.id,
    required this.name,
    required this.habitat,
    required this.moves,
    required this.particles,
    required this.sound,
    required this.soundLine,
    required this.hello,
    required this.hellos,
    required this.byes,
    required this.sounds,
    required this.puns,
    required this.facts,
    required this.collectionId,
    required this.isNew,
    required this.cells,
    required this.gridW,
    required this.gridH,
    this.face,
  });

  String get signature => moves.isEmpty ? 'hop' : moves.first;

  factory Pet.fromJson(Map<String, dynamic> j, String collectionId) {
    final palette = <String, Color>{};
    (j['palette'] as Map<String, dynamic>).forEach((k, v) => palette[k] = hex(v as String));
    final grid = (j['grid'] as List).cast<String>();
    final cells = <PixelCell>[];
    var w = 0;
    for (var y = 0; y < grid.length; y++) {
      final row = grid[y];
      if (row.length > w) w = row.length;
      for (var x = 0; x < row.length; x++) {
        final c = palette[row[x]];
        if (row[x] != '.' && c != null) cells.add(PixelCell(x, y, c));
      }
    }
    List<String> strs(String k) => ((j[k] as List?) ?? const []).cast<String>();
    return Pet(
      id: j['id'] as String,
      name: j['name'] as String,
      habitat: (j['habitat'] as String?) ?? 'land',
      moves: strs('moves'),
      particles: (j['particles'] as String?) ?? 'heart',
      sound: (j['sound'] as String?) ?? 'pop',
      soundLine: (j['soundLine'] as String?) ?? 'hi!',
      hello: (j['hello'] as String?) ?? 'Hi! Nice to meet you.',
      hellos: [(j['hello'] as String?) ?? 'Hi! Nice to meet you.', ...strs('hellos')],
      byes: strs('byes'),
      sounds: [(j['soundLine'] as String?) ?? 'hi!', ...strs('sounds')],
      puns: strs('puns'),
      facts: strs('facts'),
      collectionId: collectionId,
      isNew: (j['new'] as bool?) ?? false,
      cells: cells,
      gridW: w,
      gridH: grid.length,
      face: PetFace.fromJson(j['face'] as Map<String, dynamic>?, palette),
    );
  }
}

/// A group of pets, e.g. 'Christmas specials'. A collection with a date
/// window and showcase=true is shown at the top of All pets while active.
class PetCollection {
  final String id;
  final String name;
  final String blurb;
  final bool showcase;
  final String? from; // MM-DD
  final String? to; // MM-DD
  final bool hideOutsideWindow;
  final String? badge;
  final Color? color; // badge + showcase accent
  final String? icon; // PxIcon name shown in the badge
  final List<String> petIds;

  PetCollection({
    required this.id,
    required this.name,
    required this.blurb,
    required this.showcase,
    required this.from,
    required this.to,
    required this.hideOutsideWindow,
    required this.badge,
    this.color,
    this.icon,
    required this.petIds,
  });

  static int _md(String s) {
    final p = s.split('-');
    return int.parse(p[0]) * 100 + int.parse(p[1]);
  }

  bool isActive(DateTime now) {
    if (from == null || to == null) return true;
    final x = now.month * 100 + now.day;
    final a = _md(from!);
    final b = _md(to!);
    return a <= b ? (x >= a && x <= b) : (x >= a || x <= b);
  }
}
