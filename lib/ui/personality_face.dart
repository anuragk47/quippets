import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../stage/face.dart';
import '../stage/pet_stage.dart' show paintPetPose;

/// The pet beside a personality in the sheet: the face that goes with it and,
/// for some, something to wear. Drawn on a 24×24-cell box: the sprite in the
/// middle with room above for a hat and room below for a chain.
class PersonalityFace extends StatelessWidget {
  final Pet pet;
  final String mood;
  final String? wear;
  final double size;
  const PersonalityFace(this.pet, {super.key, required this.mood, this.wear, this.size = 48});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _FacePainter(pet, mood, wear)),
      );
}

class _FacePainter extends CustomPainter {
  final Pet pet;
  final String mood;
  final String? wear;
  _FacePainter(this.pet, this.mood, this.wear);

  @override
  void paint(Canvas canvas, Size size) => paintPersonalityFace(canvas, size, pet, mood, wear);

  @override
  bool shouldRepaint(covariant _FacePainter old) => old.pet.id != pet.id || old.mood != mood || old.wear != wear;
}

/// Draws the pet, its face and what it wears into a [size] box.
void paintPersonalityFace(Canvas canvas, Size size, Pet pet, String mood, String? wear) {
  final cell = (size.width / 24).floorToDouble().clamp(1.0, 100.0).toDouble();
  final ox = ((size.width - cell * 24) / 2).roundToDouble() + cell * 4;
  final oy = ((size.height - cell * 24) / 2).roundToDouble() + cell * 5;
  paintPetPose(canvas, pet, cell, Offset(ox + cell * pet.gridW / 2, oy + cell * pet.gridH), mood, upright: true);
  final occ = _Occ(pet);
  final s = cell / 2;
  final paint = Paint()..isAntiAlias = false;
  for (final p in wearPixels(pet, wear)) {
    if (p.clip && !occ.has((p.x / 2).floor(), (p.y / 2).floor())) continue;
    paint.color = p.color;
    canvas.drawRect(Rect.fromLTWH(ox + p.x * s, oy + p.y * s, s + .3, s + .3), paint);
  }
}

/// One accessory pixel, in half sprite cells from the sprite's top left.
/// [clip]: only drawn over the pet (a chain or tie worn on its body).
class WearPx {
  final int x;
  final int y;
  final Color color;
  final bool clip;
  const WearPx(this.x, this.y, this.color, {this.clip = false});
}

const _ink = Color(0xFF1E1830);
const _white = Color(0xFFFFFFFF);
const _gold = Color(0xFFFFCF4A);
const _goldDark = Color(0xFFC9821E);

class _Occ {
  final Set<int> _cells;
  _Occ(Pet pet) : _cells = {for (final c in pet.cells) c.x * 1000 + c.y};
  bool has(int x, int y) => x >= 0 && y >= 0 && _cells.contains(x * 1000 + y);
  Iterable<Point<int>> get all => _cells.map((k) => Point(k ~/ 1000, k % 1000));
}

/// Where something worn round the neck goes, in sprite cells: under the
/// mouth (or between and below the eyes). For a pet seen side-on (one eye),
/// the column under its head with the most body below it.
({double x, double y}) _neck(PetFace f, _Occ occ) {
  final eyes = f.eyes;
  if (eyes.length == 1) {
    final ex = eyes.first.at.dx, ey = eyes.first.at.dy;
    final y0 = (ey + 2).floor();
    var bestX = ex.floor();
    var bestRun = -1;
    var bestDist = double.infinity;
    for (var x = ex.floor() - 4; x <= ex.floor() + 4; x++) {
      var run = 0;
      while (occ.has(x, y0 + run) && occ.has(x - 1, y0 + run) && occ.has(x + 1, y0 + run)) {
        run++;
      }
      final dist = (x + .5 - ex).abs();
      if (run > bestRun || (run == bestRun && dist < bestDist)) {
        bestRun = run;
        bestDist = dist;
        bestX = x;
      }
    }
    return (x: bestX + .5, y: y0.toDouble());
  }
  final m = f.mouth;
  if (m != null) return (x: m.at.dx, y: m.at.dy + 1.5);
  if (eyes.length == 2) return (x: (eyes[0].at.dx + eyes[1].at.dx) / 2, y: eyes[0].at.dy + 3);
  return (x: 8, y: 9);
}

/// How many cells of body there are straight down from a point.
int _room(_Occ occ, double x, double y) {
  var n = 0;
  while (occ.has(x.floor(), y.floor() + n)) {
    n++;
  }
  return n;
}

/// The row just under the pet's lowest cell near column [x] (for a head
/// with no body, things worn round the neck hang below it).
double _under(_Occ occ, double x) {
  var bottom = -1;
  for (final p in occ.all) {
    if ((p.x + .5 - x).abs() < 1 && p.y > bottom) bottom = p.y;
  }
  return bottom + 1.0;
}

/// The pixels for [wear]: party_hat, sparkles, tie (or a coffee mug for a
/// pet with no body to wear it on), shades_chain, glasses.
List<WearPx> wearPixels(Pet pet, String? wear) {
  final face = pet.face;
  if (wear == null) return const [];
  final occ = _Occ(pet);
  final out = <WearPx>[];
  void put(int x, int y, Color c, {bool clip = false}) => out.add(WearPx(x, y, c, clip: clip));

  if (wear == 'sparkles') {
    const spots = [(-4, 10, Color(0xFFC9A9FF)), (36, 5, _gold), (35, 23, Color(0xFFC9A9FF))];
    for (final (x, y, c) in spots) {
      for (final d in const [(1, 0), (2, 0), (-1, 0), (-2, 0), (0, 1), (0, 2), (0, -1), (0, -2)]) {
        put(x + d.$1, y + d.$2, c);
      }
      put(x, y, _white);
    }
    return out;
  }
  if (face == null || face.eyes.isEmpty) return out;
  final eyes = face.eyes;

  if (wear == 'glasses' || wear == 'shades_chain') {
    final shades = wear == 'shades_chain';
    final boxes = <({int x, int y, int w, int h})>[];
    for (final e in eyes) {
      final g = FaceGlyphs.eye(e.cls, 'open');
      final gw = g == null ? 4 : g.first.length, gh = g == null ? 4 : g.length;
      final w = gw + 2, h = max(4, gh);
      boxes.add((x: (e.at.dx * 2 - w / 2).round(), y: (e.at.dy * 2 - h / 2).round(), w: w, h: h));
    }
    for (final b in boxes) {
      for (var y = b.y; y < b.y + b.h; y++) {
        for (var x = b.x; x < b.x + b.w; x++) {
          final edge = x == b.x || x == b.x + b.w - 1 || y == b.y || y == b.y + b.h - 1;
          if (shades) {
            put(x, y, x == b.x + 1 && y == b.y + 1 ? _white : _ink);
          } else if (edge) {
            put(x, y, _ink);
          }
        }
      }
    }
    if (boxes.length == 2) {
      boxes.sort((a, b) => a.x.compareTo(b.x));
      final a = boxes[0], b = boxes[1];
      for (var x = a.x + a.w; x < b.x; x++) {
        put(x, a.y + (shades ? 0 : 1), _ink);
      }
    } else {
      // Seen side-on: an arm back towards the ear.
      final b = boxes.first;
      final from = face.mirror ? b.x + b.w : b.x - 4;
      for (var x = from; x < from + 4; x++) {
        put(x, b.y, _ink);
      }
    }
    if (!shades) return out;

    // A gold chain round the neck, with a pendant.
    final n = _neck(face, occ);
    final worn = _room(occ, n.x, n.y) >= 3;
    final cx = (n.x * 2).round();
    final ay = ((worn ? n.y : _under(occ, n.x)) * 2).round() - 1;
    const hw = 6;
    for (var i = -hw; i <= hw; i++) {
      final dy = (3 * (1 - (i / hw) * (i / hw))).round();
      put(cx + i, ay + dy, i.isEven ? _gold : _goldDark, clip: worn);
      put(cx + i, ay + dy + 1, i.isEven ? _goldDark : _gold, clip: worn);
    }
    for (var y = ay + 4; y <= ay + 6; y++) {
      put(cx - 1, y, y == ay + 4 ? const Color(0xFFFFF1B0) : _gold, clip: worn);
      put(cx, y, _gold, clip: worn);
    }
    return out;
  }

  if (wear == 'tie') {
    final n = _neck(face, occ);
    if (_room(occ, n.x, n.y) >= 4) {
      const art = ['.kk.', '.kk.', '.tt.', 'tttt', 'tttt', 'tttt', '.tt.'];
      final cx = (n.x * 2).round(), ay = (n.y * 2).round() + 1;
      final tie = <int, Color>{};
      for (var y = 0; y < art.length; y++) {
        for (var x = 0; x < art[y].length; x++) {
          if (art[y][x] == '.') continue;
          tie[(cx - 2 + x) * 1000 + ay + y] = art[y][x] == 'k' ? const Color(0xFFB23A2E) : const Color(0xFFE8553F);
        }
      }
      for (final k in tie.keys) {
        final x = k ~/ 1000, y = k % 1000;
        for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          if (!tie.containsKey((x + d.$1) * 1000 + y + d.$2)) put(x + d.$1, y + d.$2, _ink, clip: true);
        }
      }
      tie.forEach((k, c) => put(k ~/ 1000, k % 1000, c, clip: true));
      return out;
    }
    // No body to wear a tie on: a mug of office coffee beside it instead.
    const mug = ['.s..s...', '..s..s..', 'KKKKKK..', 'KWWWWKKK', 'KWrrWK.K', 'KWWWWKKK', 'KWWWWK..', '.KKKK...'];
    const colors = {'s': Color(0xFFC8C2DA), 'K': _ink, 'W': Color(0xFFF4EFFC), 'r': Color(0xFFE8553F)};
    final x0 = pet.gridW * 2, y0 = pet.gridH * 2 - mug.length;
    for (var y = 0; y < mug.length; y++) {
      for (var x = 0; x < mug[y].length; x++) {
        final c = colors[mug[y][x]];
        if (c != null) put(x0 + x, y0 + y, c);
      }
    }
    return out;
  }

  if (wear == 'party_hat') {
    final m = face.mouth;
    final cx = eyes.length == 2 ? (eyes[0].at.dx + eyes[1].at.dx) / 2 : (m?.at.dx ?? eyes.first.at.dx);
    final c = cx.floor();
    var top = 999;
    for (final p in occ.all) {
      if ((p.x == c || p.x == c - 1) && p.y < top) top = p.y;
    }
    if (top == 999) top = 0;
    final bx = (cx * 2).round(), by = top * 2 + 1;
    for (var r = 0; r < 8; r++) {
      final w = max(1, (6 * (r + 1) / 8).round());
      final y = by - 8 + r;
      for (var x = bx - w ~/ 2 - w % 2; x < bx + w ~/ 2; x++) {
        put(x, y, ((x + y) / 2).floor() % 2 == 1 ? const Color(0xFFFF5C8A) : _gold);
      }
    }
    for (final (x, y) in [(bx - 1, by - 10), (bx, by - 10), (bx - 1, by - 9), (bx, by - 9)]) {
      put(x, y, _white);
    }
  }
  return out;
}
