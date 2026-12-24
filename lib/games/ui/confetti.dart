import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/tokens.dart';
import '../../stage/particles.dart' show heartShape;
import 'game_kit.dart';

/// Two party poppers from the bottom corners, over the whole page. It's gone
/// by itself after a few seconds and never gets in the way of a tap.
class Confetti extends StatefulWidget {
  final VoidCallback onDone;
  const Confetti({super.key, required this.onDone});

  /// Throws it over [context]'s page, unless the phone asks for calm.
  static OverlayEntry? over(BuildContext context) {
    if (calm(context)) return null;
    late final OverlayEntry e;
    e = OverlayEntry(builder: (_) => Positioned.fill(child: IgnorePointer(child: ExcludeSemantics(child: Confetti(onDone: () => e.remove())))));
    Overlay.of(context).insert(e);
    return e;
  }

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  static const seconds = 3.6;
  late final _t = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    })
    ..forward();
  late final _bits = _throw(Random());

  static List<_Bit> _throw(Random r) {
    double between(double a, double b) => a + r.nextDouble() * (b - a);
    const colours = [C.accent, Color(0xFFFF8FA3), Color(0xFF6FE8B8), Color(0xFF7CD4FF), Color(0xFFC9A9FF), Color(0xFFF3EEFF)];
    return [
      for (var i = 0; i < 110; i++)
        _Bit(
          left: i.isEven,
          delay: i < 70 ? between(0, .12) : between(.45, .6), // a second, smaller pop
          angle: between(.95, 1.45),
          power: between(.75, 1.75),
          fall: between(90, 190),
          sway: between(0, 2 * pi),
          spin: between(5, 12),
          size: r.nextInt(3) == 0 ? 10 : 7,
          heart: r.nextInt(9) == 0,
          colour: colours[r.nextInt(colours.length)],
        ),
    ];
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(painter: _ConfettiPainter(_t, _bits), size: Size.infinite));
}

class _Bit {
  final bool left, heart;
  final double delay, angle, power, fall, sway, spin, size;
  final Color colour;
  const _Bit({
    required this.left,
    required this.heart,
    required this.delay,
    required this.angle,
    required this.power,
    required this.fall,
    required this.sway,
    required this.spin,
    required this.size,
    required this.colour,
  });
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> t;
  final List<_Bit> bits;
  _ConfettiPainter(this.t, this.bits) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    const drag = 2.4;
    final now = t.value * _ConfettiState.seconds;
    final wide = min(size.width, 900.0); // big screens: thrown harder, not from further away
    final x0 = (size.width - wide) / 2;
    final paint = Paint()..isAntiAlias = false;
    for (final b in bits) {
      final s = now - b.delay;
      if (s <= 0) continue;
      // Thrown up, slowed by the air, then fluttering down.
      final push = (1 - exp(-drag * s)) / drag;
      final up = sin(b.angle) * b.power * size.height * 1.25, out = cos(b.angle) * b.power * wide * 1.5;
      final along = out * push + sin(s * 3 + b.sway) * 10;
      final x = b.left ? x0 + along : x0 + wide - along;
      final y = size.height * .98 - up * push + b.fall * s * s * .55;
      if (y > size.height + 20) continue;
      paint.color = b.colour.withValues(alpha: ((_ConfettiState.seconds - now) / .7).clamp(0.0, 1.0));
      if (b.heart) {
        final u = b.size * .32;
        for (final (r, row) in heartShape.indexed) {
          for (var c = 0; c < row.length; c++) {
            if (row[c] == 'X') canvas.drawRect(Rect.fromLTWH(x + c * u, y + r * u, u + .3, u + .3), paint);
          }
        }
      } else {
        // Turning over in the air: wide, edge on, wide.
        final w = b.size * max(.25, cos(s * b.spin + b.sway).abs());
        canvas.drawRect(Rect.fromCenter(center: Offset(x, y), width: w, height: b.size * .8), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => false;
}
