import 'dart:math';

import 'package:flutter/animation.dart';

/// One keyframe of a move. Offsets are in 'design pixels' for a 160px
/// sprite and get scaled to the real sprite size. [flip] is a turn around
/// the vertical axis in degrees (used by spin).
class KF {
  final double dx, dy, sx, sy, rot, flip;
  const KF({this.dx = 0, this.dy = 0, this.sx = 1, this.sy = 1, this.rot = 0, this.flip = 0});

  static const id = KF();

  KF lerp(KF b, double t) => KF(
        dx: dx + (b.dx - dx) * t,
        dy: dy + (b.dy - dy) * t,
        sx: sx + (b.sx - sx) * t,
        sy: sy + (b.sy - sy) * t,
        rot: rot + (b.rot - rot) * t,
        flip: flip + (b.flip - flip) * t,
      );

  /// Pulls a frame towards rest, for small ambient fidgets.
  KF soften(double a) => KF.id.lerp(this, a);
}

class Move {
  final String name;
  final int ms;
  final List<KF> frames;
  const Move(this.name, this.ms, this.frames);

  static const _ease = Cubic(0.3, 0.7, 0.4, 1);

  /// Frames are evenly spaced; the easing applies inside each segment,
  /// like CSS keyframes in the web prototype.
  KF at(double t) {
    if (t <= 0) return frames.first;
    if (t >= 1) return frames.last;
    final seg = frames.length - 1;
    final p = t * seg;
    final i = min(p.floor(), seg - 1);
    return frames[i].lerp(frames[i + 1], _ease.transform(p - i));
  }
}

const _i = KF.id;

/// The move library (Motion & sound board). Add a move here and any pet
/// can use it by name in its JSON.
const moves = <String, Move>{
  'hop': Move('hop', 650, [_i, KF(dy: -24, sx: .94, sy: 1.08), KF(sx: 1.14, sy: .86), KF(dy: -12), KF(sx: 1.06, sy: .94), _i]),
  'jump': Move('jump', 850, [KF(sx: 1.18, sy: .78), KF(dy: -72, sx: .92, sy: 1.1, rot: -8), KF(dy: -80, rot: 8), KF(sx: 1.22, sy: .78), _i]),
  'stretch': Move('stretch', 850, [_i, KF(sx: .84, sy: 1.38), KF(sx: .88, sy: 1.32), KF(sx: 1.16, sy: .84), _i]),
  'squash': Move('squash', 650, [_i, KF(sx: 1.38, sy: .6), KF(sx: .84, sy: 1.22), KF(sx: 1.08, sy: .92), _i]),
  'wiggle': Move('wiggle', 750, [_i, KF(rot: -15), KF(rot: 15), KF(rot: -11), KF(rot: 11), KF(rot: -5), _i]),
  'waddle': Move('waddle', 950, [_i, KF(dx: -9, rot: -11), _i, KF(dx: 9, rot: 11), _i, KF(dx: -9, rot: -11), _i]),
  'spin': Move('spin', 700, [_i, KF(dy: -16, flip: 180), KF(flip: 360)]),
  'flutter': Move('flutter', 1350, [_i, KF(dx: -16, dy: -26, rot: -10), KF(dx: 14, dy: -44, rot: 10), KF(dx: 18, dy: -16, rot: 6), KF(dx: -12, dy: -32, rot: -8), _i]),
  'scuttle': Move('scuttle', 800, [_i, KF(dx: -22), KF(dx: -22, rot: -5), KF(dx: 22), KF(dx: 22, rot: 5), _i]),
  'shake': Move('shake', 750, [_i, KF(sx: 1.18, sy: 1.18), KF(dx: -4, sx: 1.18, sy: 1.18), KF(dx: 4, sx: 1.18, sy: 1.18), KF(dx: -4, sx: 1.18, sy: 1.18), KF(dx: 4, sx: 1.18, sy: 1.18), KF(sx: 1.18, sy: 1.18), _i]),
  'slide': Move('slide', 1900, [_i, KF(dx: 28, sx: 1.06, sy: .94), KF(dx: 28), _i]),
  'roll': Move('roll', 900, [_i, KF(dx: -22, rot: -180), KF(rot: -360)]),
  'dive': Move('dive', 950, [_i, KF(dy: 14, sx: .9, sy: .9, rot: 20), KF(dy: -34, rot: -25), KF(dy: -6, rot: 10), _i]),
  'float': Move('float', 1450, [_i, KF(dy: -32, sx: .9, sy: 1.16), KF(dy: -38, sx: 1.12, sy: .9), KF(dy: -10, sx: .95, sy: 1.05), _i]),
  'tilt': Move('tilt', 1250, [_i, KF(rot: -22), KF(rot: -22), KF(rot: 18), KF(rot: 18), _i]),
  'shrink': Move('shrink', 1050, [_i, KF(sx: 1.22, sy: .38), KF(sx: 1.22, sy: .38), KF(sx: 1.1, sy: .9), _i]),
  'pounce': Move('pounce', 850, [_i, KF(dx: -6, sx: 1.2, sy: .75), KF(dx: 18, dy: -42, rot: 12), KF(dx: 26, sx: 1.15, sy: .85), _i]),
  'sway': Move('sway', 1200, [_i, KF(rot: -8), KF(rot: 8), KF(rot: -6), KF(rot: 6), _i]),
  'nudge': Move('nudge', 380, [_i, KF(dy: -6), _i]),
  'land': Move('land', 420, [KF(sx: 1.3, sy: .7), KF(sx: .92, sy: 1.1), _i]),
  'wake': Move('wake', 750, [KF(sx: 1.1, sy: .85), KF(dy: -10, sx: .9, sy: 1.15), KF(dx: -3), KF(dx: 3), _i]),
};

Move moveNamed(String n) => moves[n] ?? moves['hop']!;
