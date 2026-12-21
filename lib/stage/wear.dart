import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'face.dart';

/// Things a pet can wear: in the personality sheet, and on the stage for a
/// moment when a line suits it (see [wearFor] in pet_stage.dart).
abstract class Wear {
  static const partyHat = 'party_hat';
  static const sparkles = 'sparkles';
  static const shadesChain = 'shades_chain';
  static const shades = 'shades';
  static const glasses = 'glasses';
  static const heartShades = 'heart_shades';
  static const crown = 'crown';
  static const gradCap = 'grad_cap';
  static const wizardHat = 'wizard_hat';
  static const nightcap = 'nightcap';
  static const headphones = 'headphones';
  static const badge = 'badge';

  static const all = [
    partyHat, sparkles, shadesChain, shades, glasses, heartShades,
    crown, gradCap, wizardHat, nightcap, headphones, badge,
  ];
}

/// One accessory pixel, in half sprite cells from the sprite's top left.
/// [clip]: only drawn over the pet (a chain worn on its body).
/// [head]: moves with the head (hats, glasses), else with the body.
class WearPx {
  final int x;
  final int y;
  final Color color;
  final bool clip;
  final bool head;
  const WearPx(this.x, this.y, this.color, {this.clip = false, this.head = true});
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

/// The row just under the head at column [x], going down from row [from]
/// (for a head with no body below, a chain hangs from there: under the
/// chin, or under a snake's jaw, not under the whole pet).
double _under(_Occ occ, double x, double from) {
  final cx = x.floor();
  var y = from.floor();
  while (y < 40 && !occ.has(cx, y)) {
    y++; // start inside the pet
  }
  while (y < 40 && occ.has(cx, y)) {
    y++;
  }
  return y.toDouble();
}

/// Where a hat sits: the middle of the head (between the eyes) and the top
/// row of the pet over it, in sprite cells.
({double cx, int top}) _crown(PetFace face, _Occ occ) {
  final eyes = face.eyes;
  final m = face.mouth;
  final cx = eyes.length == 2 ? (eyes[0].at.dx + eyes[1].at.dx) / 2 : (m?.at.dx ?? eyes.first.at.dx);
  final c = cx.floor();
  var top = 999;
  for (final p in occ.all) {
    if ((p.x == c || p.x == c - 1) && p.y < top) top = p.y;
  }
  return (cx: cx, top: top == 999 ? 0 : top);
}

/// The pixels for [wear] (one of [Wear.all]) on [pet]. Empty when it
/// doesn't fit this pet (no face to put it on).
List<WearPx> wearPixels(Pet pet, String? wear) {
  final face = pet.face;
  if (wear == null) return const [];
  final occ = _Occ(pet);
  final out = <WearPx>[];
  void put(int x, int y, Color c, {bool clip = false, bool head = true}) => out.add(WearPx(x, y, c, clip: clip, head: head));

  /// Pixel art with [colors] for its letters, outlined in ink, its bottom row
  /// at [bottom] and centred on [cx] (half cells).
  void art(List<String> rows, Map<String, Color> colors, int cx, int bottom, {bool outline = true}) {
    final w = rows.fold<int>(0, (a, r) => max(a, r.length));
    final left = cx - w ~/ 2;
    final top = bottom - rows.length + 1;
    final px = <int, Color>{};
    for (var y = 0; y < rows.length; y++) {
      for (var x = 0; x < rows[y].length; x++) {
        final c = colors[rows[y][x]];
        if (c != null) px[(left + x + 500) * 1000 + top + y + 500] = c;
      }
    }
    if (outline) {
      final ring = <int>{};
      for (final k in px.keys) {
        for (final d in const [1000, -1000, 1, -1]) {
          if (!px.containsKey(k + d)) ring.add(k + d);
        }
      }
      for (final k in ring) {
        put(k ~/ 1000 - 500, k % 1000 - 500, _ink);
      }
    }
    px.forEach((k, c) => put(k ~/ 1000 - 500, k % 1000 - 500, c));
  }

  if (wear == Wear.sparkles) {
    const spots = [(-4, 10, Color(0xFFC9A9FF)), (36, 5, _gold), (35, 23, Color(0xFFC9A9FF))];
    for (final (x, y, c) in spots) {
      for (final d in const [(1, 0), (2, 0), (-1, 0), (-2, 0), (0, 1), (0, 2), (0, -1), (0, -2)]) {
        put(x + d.$1, y + d.$2, c, head: false);
      }
      put(x, y, _white, head: false);
    }
    return out;
  }
  if (face == null || face.eyes.isEmpty) return out;
  final eyes = face.eyes;

  if (wear == Wear.glasses || wear == Wear.shades || wear == Wear.shadesChain || wear == Wear.heartShades) {
    final dark = wear != Wear.glasses;
    final hearts = wear == Wear.heartShades;
    final boxes = <({int x, int y, int w, int h})>[];
    for (final e in eyes) {
      final g = FaceGlyphs.eye(e.cls, 'open');
      final gw = g == null ? 4 : g.first.length, gh = g == null ? 4 : g.length;
      final w = gw + 2, h = max(4, gh);
      boxes.add((x: (e.at.dx * 2 - w / 2).round(), y: (e.at.dy * 2 - h / 2).round(), w: w, h: h));
    }
    // On a dark face (penguin) frames are drawn light so they still show:
    // dark on both sides of the lenses.
    final skin = {for (final c in pet.cells) c.x * 1000 + c.y: c.color};
    bool darkAt(int hx, int hy) {
      final c = skin[(hx / 2).floor() * 1000 + (hy / 2).floor()];
      return c != null && c.computeLuminance() < .06;
    }

    // Look at the pet under each frame's edge (outlines and eye whites
    // aside): mostly dark (penguin, ladybug) means light frames.
    var nDark = 0, nLit = 0;
    for (final b in boxes) {
      for (var x = b.x - 1; x <= b.x + b.w; x++) {
        for (final y in [b.y - 1, b.y + b.h]) {
          final c = skin[(x / 2).floor() * 1000 + (y / 2).floor()];
          if (c == null) continue;
          if (darkAt(x, y)) {
            nDark++;
          } else {
            nLit++;
          }
        }
      }
    }
    final frame = nDark > nLit * 2 ? const Color(0xFFC9C3E0) : _ink;
    for (final b in boxes) {
      if (hearts) {
        // A heart over each eye, at least 7 wide.
        final big = b.w >= 8;
        final heart = big
            ? const ['.KK..KK.', 'KppKKppK', 'KpWppppK', 'KppppppK', '.KppppK.', '..KppK..', '...KK...']
            : const ['.K.K.', 'KpKpK', 'KWppK', '.KpK.', '..K..'];
        final hw = heart.first.length;
        final x0 = b.x + (b.w - hw) ~/ 2, y0 = b.y + (b.h - heart.length) ~/ 2;
        for (var y = 0; y < heart.length; y++) {
          for (var x = 0; x < hw; x++) {
            final ch = heart[y][x];
            if (ch == '.') continue;
            put(x0 + x, y0 + y, ch == 'K' ? _ink : (ch == 'W' ? _white : const Color(0xFFFF5C8A)));
          }
        }
        continue;
      }
      for (var y = b.y; y < b.y + b.h; y++) {
        for (var x = b.x; x < b.x + b.w; x++) {
          final edge = x == b.x || x == b.x + b.w - 1 || y == b.y || y == b.y + b.h - 1;
          if (dark) {
            put(x, y, x == b.x + 1 && y == b.y + 1 ? _white : (edge ? frame : _ink));
          } else if (edge) {
            put(x, y, frame);
          }
        }
      }
    }
    if (boxes.length == 2) {
      boxes.sort((a, b) => a.x.compareTo(b.x));
      final a = boxes[0], b = boxes[1];
      for (var x = a.x + a.w; x < b.x; x++) {
        put(x, a.y + (dark && !hearts ? 0 : 1), hearts ? _ink : frame);
      }
    } else {
      // Seen side-on: an arm back towards the ear.
      final b = boxes.first;
      final from = face.mirror ? b.x + b.w : b.x - 4;
      for (var x = from; x < from + 4; x++) {
        put(x, b.y + (hearts ? 1 : 0), hearts ? _ink : frame);
      }
    }
    if (wear != Wear.shadesChain) return out;

    // A gold chain round the neck, with a pendant.
    final n = _neck(face, occ);
    final worn = _room(occ, n.x, n.y) >= 3;
    final cx = (n.x * 2).round();
    final from = eyes.length == 1 ? eyes.first.at.dy : n.y - 1;
    final ay = ((worn ? n.y : _under(occ, n.x, from)) * 2).round() - 1;
    const hw = 6;
    for (var i = -hw; i <= hw; i++) {
      final dy = (3 * (1 - (i / hw) * (i / hw))).round();
      put(cx + i, ay + dy, i.isEven ? _gold : _goldDark, clip: worn, head: false);
      put(cx + i, ay + dy + 1, i.isEven ? _goldDark : _gold, clip: worn, head: false);
    }
    for (var y = ay + 4; y <= ay + 6; y++) {
      put(cx - 1, y, y == ay + 4 ? const Color(0xFFFFF1B0) : _gold, clip: worn, head: false);
      put(cx, y, _gold, clip: worn, head: false);
    }
    return out;
  }

  if (wear == Wear.badge) {
    // An office ID card on a lanyard: the cord comes down from either side
    // of the neck to a clip, the card hangs from it. On the body when there's
    // room, else under the chin like the chain.
    final n = _neck(face, occ);
    final worn = _room(occ, n.x, n.y) >= 4;
    final cx = (n.x * 2).round();
    final from = eyes.length == 1 ? eyes.first.at.dy : n.y - 1;
    // Under a chin, the card is pinned up over it so it doesn't dangle in the air.
    final ay = worn ? (n.y * 2).round() - 1 : (_under(occ, n.x, from) * 2).round() - 7;
    const cord = Color(0xFF3D8FD6), cordDark = Color(0xFF2A6AA8);
    for (var i = 0; i <= 4; i++) {
      // Two strands, from 5 out at the neck to 1 out at the clip.
      final dx = 5 - i;
      put(cx - dx - 1, ay + i, i.isEven ? cord : cordDark, head: false);
      put(cx + dx, ay + i, i.isEven ? cord : cordDark, head: false);
    }
    const card = [
      '..gg...',
      'WWWWWWW',
      'BBBBBBB',
      'WppWddW',
      'WppWWWW',
      'WWWdddW',
      'WWWWWWW',
    ];
    const colors = {
      'g': Color(0xFFB9B3D1),
      'W': Color(0xFFF4EFFC),
      'B': Color(0xFF3D8FD6),
      'p': Color(0xFFF2B48A),
      'd': Color(0xFF8A86A0),
    };
    final left = cx - 3, top = ay + 4;
    final px = <int, Color>{};
    for (var y = 0; y < card.length; y++) {
      for (var x = 0; x < card[y].length; x++) {
        final c = colors[card[y][x]];
        if (c != null) px[(left + x + 500) * 1000 + top + y + 500] = c;
      }
    }
    for (final k in px.keys) {
      for (final d in const [1000, -1000, 1, -1]) {
        final kk = k + d;
        if (!px.containsKey(kk) && card[0].length > 0) {
          final y = kk % 1000 - 500;
          if (y > top) put(kk ~/ 1000 - 500, y, _ink, head: false); // no outline over the clip's top
        }
      }
    }
    px.forEach((k, c) => put(k ~/ 1000 - 500, k % 1000 - 500, c, head: false));
    return out;
  }

  final hat = _crown(face, occ);
  final bx = (hat.cx * 2).round(), by = hat.top * 2 + 1; // by: hat's bottom row, on the head's top edge

  if (wear == Wear.partyHat) {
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
    return out;
  }

  if (wear == Wear.crown) {
    art(const [
      'Y.....Y.....Y',
      'YY...YYY...YY',
      'YYY.YYWYY.YYY',
      'YYYYYYYYYYYYY',
      'YYrYYYbYYYrYY',
      'YYYYYYYYYYYYY',
      'DDDDDDDDDDDDD',
    ], const {'Y': _gold, 'D': _goldDark, 'W': Color(0xFFFFF1B0), 'r': Color(0xFFFF3B5C), 'b': Color(0xFF5EC8FF)}, bx, by - 1);
    return out;
  }

  if (wear == Wear.gradCap) {
    art(const [
      '.......nn.......',
      '.....nnnnnn.....',
      '...nnnnnnnnnn...',
      '.nnnnnnnnnnnnnn.',
      'nnnnnnnmnnnnnnnn',
      '.nnnnnnnnnnnnnny',
      '...nnnnnnnnnn..y',
      '....NNNNNNNN...y',
      '....NNNNNNNN..yy',
      '....NNNNNNNN..yy',
    ], const {'n': Color(0xFF4A4270), 'N': Color(0xFF2E2850), 'm': _gold, 'y': _gold}, bx, by);
    return out;
  }

  if (wear == Wear.wizardHat) {
    art(const [
      '.........pp.....',
      '........ppp.....',
      '.......pppp.....',
      '.......pPpp.....',
      '......ppppp.....',
      '......pypPpp....',
      '.....pppppppp...',
      '.....pPppyppp...',
      '....pppppppppp..',
      '....ppyppppPpp..',
      '...pppppppppppp.',
      'PPPPPPPPPPPPPPPP',
      '.PPPPPPPPPPPPPP.',
    ], const {'p': Color(0xFF7B5CD6), 'P': Color(0xFF5A3FB0), 'y': _gold}, bx, by);
    return out;
  }

  if (wear == Wear.nightcap) {
    art(const [
      '..............WW',
      '.............WWW',
      '...........bbWW.',
      '.........bBbb...',
      '.......bBbBbb...',
      '.....bBbBbBbb...',
      '...bBbBbBbBbbb..',
      '..bBbBbBbBbBbbb.',
      '.WWWWWWWWWWWWWW.',
      '.WWWWWWWWWWWWWW.',
    ], const {'b': Color(0xFF5EC8FF), 'B': Color(0xFF3D8FD6), 'W': Color(0xFFF4EFFC)}, bx, by);
    return out;
  }

  if (wear == Wear.headphones) {
    if (eyes.length != 2) return out; // needs a face seen from the front
    // Ear cups on the sides of the head at eye height, a band over the top.
    final ey = ((eyes[0].at.dy + eyes[1].at.dy) / 2).floor();
    var l = min(eyes[0].at.dx, eyes[1].at.dx).floor(), r = max(eyes[0].at.dx, eyes[1].at.dx).floor();
    while (occ.has(l - 1, ey)) {
      l--;
    }
    while (occ.has(r + 1, ey)) {
      r++;
    }
    final lx = l * 2 - 2, rx = r * 2 + 2; // cup centres, half cells
    final cy = ey * 2 + 1;
    // The band first: a curve from the top of each cup up over the head,
    // light grey with an ink edge so it shows on dark pets and backdrops.
    const band = Color(0xFFC9C3E0);
    final topY = hat.top * 2 - 3;
    final mid = (lx + rx) / 2, half = (rx - lx) / 2;
    final line = <int>{};
    int? last;
    for (var x = lx; x <= rx; x++) {
      final t = (x - mid) / half;
      final y = (topY + (cy - 4 - topY) * t * t).round();
      line.add((x + 500) * 1000 + y + 500);
      if (last != null) {
        for (var yy = min(last, y) + 1; yy < max(last, y); yy++) {
          line.add((x + 500) * 1000 + yy + 500);
        }
      }
      last = y;
    }
    for (final k in line) {
      for (final d in const [1000, -1000, 1, -1]) {
        if (!line.contains(k + d)) put((k + d) ~/ 1000 - 500, (k + d) % 1000 - 500, _ink);
      }
    }
    for (final k in line) {
      put(k ~/ 1000 - 500, k % 1000 - 500, band);
    }
    const cup = ['.KKK.', 'KKppK', 'KpppK', 'KpWpK', 'KpppK', 'KpppK', 'KKppK', '.KKK.'];
    for (final (x0, flip) in [(lx - 2, false), (rx - 2, true)]) {
      for (var y = 0; y < cup.length; y++) {
        for (var x = 0; x < 5; x++) {
          final ch = cup[y][flip ? 4 - x : x];
          if (ch == '.') continue;
          put(x0 + x, cy - 4 + y, ch == 'K' ? _ink : (ch == 'W' ? const Color(0xFFFFB3D1) : const Color(0xFFFF5C8A)));
        }
      }
    }
    return out;
  }
  return out;
}

/// The wear on [pet] as a picture in sprite space (cell = sprite pixel):
/// the [head] part (hats, glasses) or the rest (chain, tie). Clipped pixels
/// only where the pet is.
ui.Picture recordWear(Pet pet, String wear, double cell, double pad, {required bool head}) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  final occ = _Occ(pet);
  final s = cell / 2;
  final p = Paint()..isAntiAlias = false;
  for (final px in wearPixels(pet, wear)) {
    if (px.head != head) continue;
    if (px.clip && !occ.has((px.x / 2).floor(), (px.y / 2).floor())) continue;
    p.color = px.color;
    c.drawRect(Rect.fromLTWH(px.x * s, px.y * s, s + pad, s + pad), p);
  }
  return rec.endRecording();
}

/// Whether [wear] has anything to draw on [pet].
bool wearFits(Pet pet, String wear) => wearPixels(pet, wear).isNotEmpty;
