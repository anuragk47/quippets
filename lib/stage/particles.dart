import 'dart:math';

import 'package:material_ui/material_ui.dart';

// Shared with the signs beside a pet's head (face.dart).
const heartShape = ['.X.X.', 'XXXXX', 'XXXXX', '.XXX.', '..X..'];
const noteShape = ['..XX', '..X.', '..X.', 'XXX.', 'XX..'];

/// Pixel shapes for particles ('X' = filled).
const shapes = <String, List<String>>{
  'heart': heartShape,
  'note': noteShape,
  'bubble': ['.XX.', 'X..X', 'X..X', '.XX.'],
  'star': ['..X..', '.XXX.', 'XXXXX', '.XXX.', '..X..'],
  'spark': ['.X.', 'XXX', '.X.'],
  'z': ['XXXX', '..X.', '.X..', 'XXXX'],
  'drop': ['.X.', 'XXX', '.X.'],
  'snow': ['X.X', '.X.', 'X.X'],
};

const palettes = <String, List<Color>>{
  'heart': [Color(0xFFFF5C8A), Color(0xFFFF8FB1)],
  'note': [Color(0xFF7CD4FF), Color(0xFFFFCF4A), Color(0xFFC9A9FF)],
  'bubble': [Color(0xFF9BE7FF), Color(0xFFD4F5FF)],
  'star': [Color(0xFFFFCF4A), Color(0xFFFFF3B0), Color(0xFFFF9F43)],
  'spark': [Color(0xFFFFFFFF), Color(0xFFC9A9FF), Color(0xFF7CD4FF), Color(0xFFFFCF4A)],
  'z': [Color(0xFFC9A9FF)],
  'drop': [Color(0xFF7CD4FF), Color(0xFFBFEAFF)],
  'snow': [Color(0xFFFFFFFF), Color(0xFFDCE8FF)],
};

class Particle {
  final String kind;
  final Color color;
  double x, y, vx, vy, gravity, age, life, sway, size;
  final bool grow;
  final bool radial;

  Particle({
    required this.kind,
    required this.color,
    required this.x,
    required this.y,
    this.vx = 0,
    this.vy = 0,
    this.gravity = 0,
    this.age = 0,
    this.life = 1400,
    this.sway = -1,
    this.size = 3,
    this.grow = false,
    this.radial = false,
  });

  bool get alive => age < life;

  /// k = frame time / 16.7ms, so physics is frame-rate independent.
  void step(double ms, double k) {
    age += ms;
    if (age < 0) return;
    vy += gravity * k;
    if (radial) {
      vx *= pow(.97, k).toDouble();
      vy *= pow(.985, k).toDouble();
    }
    x += vx * k;
    y += vy * k;
    if (sway >= 0) x += sin(age / 200 + sway) * (kind == 'bubble' ? 1.2 : .8) * k;
    if (grow) size = 3 + age / 500;
  }

  double get opacity => age < 0 ? 0.0 : min(1.0, (1 - age / life) * 1.6).clamp(0.0, 1.0).toDouble();
}

/// Spawns the burst for a particle kind around an origin.
List<Particle> spawn(String kind, Offset top, Offset center, Size stage, {bool big = false, Random? rng}) {
  final r = rng ?? Random();
  double rr(double a, double b) => a + r.nextDouble() * (b - a);
  Color pick() {
    final p = palettes[kind] ?? palettes['spark']!;
    return p[r.nextInt(p.length)];
  }

  final base = {'heart': 5, 'note': 4, 'bubble': 7, 'star': 9, 'spark': 10, 'z': 3, 'drop': 14, 'snow': 14}[kind] ?? 6;
  final n = base * (big ? 2 : 1);
  final out = <Particle>[];
  for (var i = 0; i < n; i++) {
    switch (kind) {
      case 'star':
      case 'spark':
        final a = rr(0, 2 * pi);
        final v = rr(2.5, 5.5) * (big ? 1.4 : 1);
        out.add(Particle(kind: kind, color: pick(), x: center.dx, y: center.dy, vx: cos(a) * v, vy: sin(a) * v - 2, gravity: .14, life: 950, radial: true));
        break;
      case 'drop':
        out.add(Particle(kind: kind, color: pick(), x: top.dx + rr(-6, 6), y: top.dy, vx: rr(-1.8, 1.8), vy: rr(-7.5, -4.5), gravity: .26, life: 1200));
        break;
      case 'z':
        out.add(Particle(kind: kind, color: pick(), x: top.dx + 14, y: top.dy, vx: .7, vy: -.75, age: -i * 280.0, life: 1700, grow: true));
        break;
      case 'snow':
        out.add(Particle(kind: kind, color: pick(), x: rr(0, stage.width), y: rr(-20, 10), vx: rr(-.3, .3), vy: rr(.9, 1.8), age: -i * 60.0, life: 2600, sway: rr(0, 6)));
        break;
      default:
        out.add(Particle(kind: kind, color: pick(), x: top.dx + rr(-22, 22), y: top.dy + rr(0, 20), vx: rr(-.6, .6), vy: rr(-1.7, -1.1),
            age: kind == 'bubble' ? -i * 90.0 : 0, life: kind == 'bubble' ? 1500 : 1400, sway: rr(0, 6)));
    }
  }
  return out;
}

void paintParticle(Canvas c, Particle p, Paint paint) {
  if (p.age < 0) return;
  final sh = shapes[p.kind] ?? shapes['spark']!;
  paint.color = p.color.withAlpha((p.opacity * 255).round());
  final s = p.size;
  final h = sh.length;
  for (var y = 0; y < h; y++) {
    final row = sh[y];
    for (var x = 0; x < row.length; x++) {
      if (row[x] != 'X') continue;
      c.drawRect(Rect.fromLTWH((p.x + (x - row.length / 2) * s).roundToDouble(), (p.y + (y - h / 2) * s).roundToDouble(), s.ceilToDouble(), s.ceilToDouble()), paint);
    }
  }
}
