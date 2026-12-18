import 'dart:math' as math;

import 'package:flutter/rendering.dart' show BoxHitTestEntry, BoxHitTestResult;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import 'kit.dart';

/// First-run tips, shown once right after onboarding (step 1 Pick, step 2
/// Move them in). Two spotlights on the pet page:
///   1. the stage: how to play (the pet stays live inside the spotlight,
///      so people can boop it right away);
///   2. the Personality row: choose what the pet says (tapping the row
///      itself opens the sheet and ends the tips).
///
/// It draws nothing until both targets have laid out, and finds them again
/// whenever the page rebuilds or the window changes size. No ticker runs
/// while it waits, so booping stays as smooth as without it.
class FirstRunTips extends StatefulWidget {
  final GlobalKey stageKey;
  final GlobalKey personalityKey;
  final String petName;
  final VoidCallback onDone;

  const FirstRunTips({super.key, required this.stageKey, required this.personalityKey, required this.petName, required this.onDone});

  @override
  State<FirstRunTips> createState() => _FirstRunTipsState();
}

class _FirstRunTipsState extends State<FirstRunTips> {
  int _step = 0;
  Rect? _hole;
  int _boops = 0;
  bool _done = false;
  Offset? _downAt;

  GlobalKey get _target => _step == 0 ? widget.stageKey : widget.personalityKey;

  /// The target's box in this overlay's coordinates, a little larger so the
  /// spotlight's border doesn't sit on the target's own edge.
  Rect? _measure() {
    final me = context.findRenderObject() as RenderBox?;
    final box = _target.currentContext?.findRenderObject() as RenderBox?;
    if (me == null || box == null || !me.hasSize || !box.hasSize || !box.attached) return null;
    final topLeft = me.globalToLocal(box.localToGlobal(Offset.zero));
    return (topLeft & box.size).inflate(_step == 0 ? 4 : 5);
  }

  void _remeasure(Duration _) {
    if (!mounted || _done) return;
    final r = _measure();
    if (r != _hole) setState(() => _hole = r);
  }

  void _next() {
    if (_step == 0) {
      setState(() => _step = 1);
    } else {
      _finish();
    }
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  // Pointer events inside the spotlight pass through to the page. Count a tap
  // (not a drag) so the card can cheer the first boop, and end the tips when
  // the Personality row is tapped (its sheet opens on the same tap).
  void _pointerDown(PointerDownEvent e) => _downAt = (_hole?.contains(e.localPosition) ?? false) ? e.localPosition : null;

  void _pointerUp(PointerUpEvent e) {
    final d = _downAt;
    _downAt = null;
    if (d == null || (e.localPosition - d).distance > 18) return;
    if (_step == 0) {
      if (_boops++ == 0) setState(() {});
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Every build (page rebuilt, window resized, step changed) checks where
    // the target is now, after layout.
    WidgetsBinding.instance.addPostFrameCallback(_remeasure);
    final hole = _hole;
    if (hole == null) return const SizedBox.expand();
    final reduce = MediaQuery.of(context).disableAnimations;
    final pad = MediaQuery.of(context).padding;

    final card = _TipCard(
      key: ValueKey('tip-$_step'),
      step: _step,
      title: _step == 0 ? (_boops > 0 ? 'Nice boop!' : 'Play with ${widget.petName}') : 'Pick a personality',
      body: _step == 0
          ? (_boops > 0 ? 'There\'s more. Try these:' : 'Try it now, right on the pet:')
          : 'Puns, roasts, fortunes, fun facts or a mix of everything. Choose what ${widget.petName} says, and change it here any time.',
      gestures: _step == 0,
      onSkip: _step == 0 ? _finish : null,
      onNext: _next,
    );

    return Focus(
      autofocus: true,
      onKeyEvent: (_, e) {
        if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
          _finish();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _pointerDown,
        onPointerUp: _pointerUp,
        child: TweenAnimationBuilder<Rect?>(
          tween: RectTween(end: hole),
          duration: reduce ? Duration.zero : const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          builder: (context, r, _) {
            final h = r ?? hole;
            return Stack(children: [
              // Blocks taps everywhere but the spotlight.
              Positioned.fill(child: _HoleBarrier(hole: h)),
              Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _SpotlightPainter(h, _step == 0 ? 26 : 18)))),
              Positioned.fill(
                child: CustomSingleChildLayout(
                  delegate: _CardPlacer(hole: hole, safe: pad),
                  child: AnimatedSwitcher(
                    duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(position: Tween(begin: const Offset(0, .06), end: Offset.zero).animate(a), child: child),
                    ),
                    child: card,
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  final int step;
  final String title;
  final String body;
  final bool gestures;
  final VoidCallback? onSkip;
  final VoidCallback onNext;
  const _TipCard({super.key, required this.step, required this.title, required this.body, required this.gestures, required this.onSkip, required this.onNext});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: C.accent, width: 2),
            boxShadow: const [BoxShadow(color: C.shadow, offset: Offset(0, 6))],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: px(20, w: 700, color: C.accent, height: 1.15)),
            const SizedBox(height: 4),
            Text(body, style: px(15, color: C.ink, height: 1.35)),
            if (gestures) ...[
              const SizedBox(height: 10),
              const _GestureGrid(),
            ],
            const SizedBox(height: 12),
            Row(children: [
              // Pixel step dots: filled up to this step.
              for (var i = 0; i < 2; i++) ...[
                Container(width: 8, height: 8, color: i <= step ? C.accent : C.line),
                const SizedBox(width: 4),
              ],
              const SizedBox(width: 4),
              Text('${step + 1} of 2', style: px(12, color: C.mute)),
              const Spacer(),
              if (onSkip != null)
                TextButton(
                  onPressed: onSkip,
                  style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 10)),
                  child: Text('Skip', style: px(15, color: C.mute)),
                ),
              const SizedBox(width: 6),
              SizedBox(
                width: 112,
                child: PrimaryButton(step == 0 ? 'Next' : 'Got it', height: 44, onTap: onNext),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// The four ways to play, two per row.
class _GestureGrid extends StatelessWidget {
  const _GestureGrid();

  static const _items = [
    ('Tap', 'boop'),
    ('Hold', 'pet'),
    ('Drag', 'toss'),
    ('Tap 5×', 'surprise'),
  ];

  @override
  Widget build(BuildContext context) {
    Widget cell((String, String) g) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: C.raised, borderRadius: BorderRadius.circular(10)),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: g.$1, style: px(14, w: 700, color: C.sky)),
              TextSpan(text: '  ${g.$2}', style: px(14, color: C.ink)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        );
    return Column(children: [
      for (var r = 0; r < 2; r++) ...[
        if (r > 0) const SizedBox(height: 6),
        Row(children: [
          Expanded(child: cell(_items[r * 2])),
          const SizedBox(width: 6),
          Expanded(child: cell(_items[r * 2 + 1])),
        ]),
      ],
    ]);
  }
}

/// Dims the page and cuts a rounded hole with a yellow border.
class _SpotlightPainter extends CustomPainter {
  final Rect hole;
  final double radius;
  _SpotlightPainter(this.hole, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(hole, Radius.circular(radius));
    final dim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rr);
    canvas.drawPath(dim, Paint()..color = C.scrim);
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = C.accent,
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.hole != hole || old.radius != radius;
}

/// Swallows pointer events outside [hole]; inside it, lets them through to
/// the page underneath.
class _HoleBarrier extends LeafRenderObjectWidget {
  final Rect hole;
  const _HoleBarrier({required this.hole});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHoleBarrier(hole);

  @override
  void updateRenderObject(BuildContext context, _RenderHoleBarrier r) => r.hole = hole;
}

class _RenderHoleBarrier extends RenderBox {
  Rect hole;
  _RenderHoleBarrier(this.hole);

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position) || hole.contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

/// Puts the card next to the spotlight where it covers the least of it.
class _CardPlacer extends SingleChildLayoutDelegate {
  final Rect hole;
  final EdgeInsets safe;
  _CardPlacer({required this.hole, required this.safe});

  static const _gap = 14.0;
  static const _margin = 16.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: math.max(0, constraints.maxWidth - 2 * _margin), maxHeight: math.max(0, constraints.maxHeight - safe.vertical - 2 * _margin));

  @override
  Offset getPositionForChild(Size size, Size card) {
    final top = safe.top + _margin;
    final bottom = size.height - safe.bottom - _margin;
    double centredX(double cx) => (cx - card.width / 2).clamp(_margin, math.max(_margin, size.width - _margin - card.width));
    double clampY(double y) => y.clamp(top, math.max(top, bottom - card.height));

    final maxX = math.max(_margin, size.width - _margin - card.width);
    // Below, above, right, left: each pushed back on screen if it doesn't
    // fit, then the one that covers the least of the spotlight wins (ties go
    // to the earlier one). On a phone with a tall stage that's the bottom of
    // the screen, over the floor; on a wide screen, beside the stage.
    final options = [
      Offset(centredX(hole.center.dx), clampY(hole.bottom + _gap)),
      Offset(centredX(hole.center.dx), clampY(hole.top - _gap - card.height)),
      Offset((hole.right + _gap).clamp(_margin, maxX), clampY(hole.center.dy - card.height / 2)),
      Offset((hole.left - _gap - card.width).clamp(_margin, maxX), clampY(hole.center.dy - card.height / 2)),
    ];
    double covered(Offset o) {
      final r = (o & card).intersect(hole);
      return r.width <= 0 || r.height <= 0 ? 0 : r.width * r.height;
    }

    var best = options.first;
    for (final o in options.skip(1)) {
      if (covered(o) < covered(best) - 1) best = o;
    }
    return best;
  }

  @override
  bool shouldRelayout(_CardPlacer old) => old.hole != hole || old.safe != safe;
}
