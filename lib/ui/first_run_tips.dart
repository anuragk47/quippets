import 'dart:math' as math;

import 'package:flutter/rendering.dart' show BoxHitTestEntry, BoxHitTestResult;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import 'kit.dart';

/// First-run tips, shown once right after onboarding (step 1 Pick, step 2
/// Move them in). Two tips on the pet page:
///   1. how to play, in place of the pet's card. Nothing is dimmed and the
///      pet stays live, so people can boop it right away;
///   2. a spotlight on the Personality row, with the tip above it: choose
///      what the pet says (tapping the row itself opens the sheet and ends
///      the tips).
///
/// It draws nothing until both targets have laid out, and finds them again
/// whenever the page rebuilds or the window changes size. No ticker runs
/// while it waits, so booping stays as smooth as without it.
class FirstRunTips extends StatefulWidget {
  final GlobalKey stageKey;

  /// The pet's card: tip 1 covers it.
  final GlobalKey cardKey;
  final GlobalKey personalityKey;
  final String petName;
  final VoidCallback onDone;

  const FirstRunTips({super.key, required this.stageKey, required this.cardKey, required this.personalityKey, required this.petName, required this.onDone});

  @override
  State<FirstRunTips> createState() => _FirstRunTipsState();
}

class _FirstRunTipsState extends State<FirstRunTips> {
  int _step = 0;
  Rect? _hole; // where taps reach the page
  Rect? _cardAt; // the pet's card
  int _boops = 0;
  bool _done = false;
  Offset? _downAt;

  Rect? _rectOf(GlobalKey key) {
    final me = context.findRenderObject() as RenderBox?;
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (me == null || box == null || !me.hasSize || !box.hasSize || !box.attached) return null;
    return me.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
  }

  /// Step 1: the stage without the card (beside it on an open iPhone Duo,
  /// above it everywhere else). Step 2: the row, a little larger so the
  /// spotlight's border doesn't sit on its edge.
  Rect? _measure(Rect card) {
    if (_step == 1) return _rectOf(widget.personalityKey)?.inflate(5);
    final stage = _rectOf(widget.stageKey);
    if (stage == null) return null;
    final beside = card.left > stage.left + stage.width * .4;
    return beside ? Rect.fromLTRB(stage.left, stage.top, card.left, stage.bottom) : Rect.fromLTRB(stage.left, stage.top, stage.right, math.min(stage.bottom, card.top));
  }

  void _remeasure(Duration _) {
    if (!mounted || _done) return;
    final card = _rectOf(widget.cardKey);
    final r = card == null ? null : _measure(card);
    if (r != _hole || card != _cardAt) {
      setState(() {
        _hole = r;
        _cardAt = card;
      });
    }
  }

  void _next() {
    if (_step == 0) {
      setState(() {
        _step = 1;
        final card = _cardAt;
        if (card != null) _hole = _measure(card) ?? _hole;
      });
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
    final hole = _hole, at = _cardAt;
    if (hole == null || at == null) return const SizedBox.expand();
    final reduce = MediaQuery.of(context).disableAnimations;
    final pad = MediaQuery.of(context).padding;

    final card = _TipCard(
      key: ValueKey('tip-$_step'),
      step: _step,
      title: _step == 0 ? (_boops > 0 ? 'Nice boop!' : 'Play with ${widget.petName}') : 'Give ${widget.petName} a personality',
      body: _step == 0
          ? (_boops > 0 ? 'There\'s more. Try these:' : 'Try it now, right on the pet:')
          : 'Goofball, Sassy, Sweetheart, Mystic, Brainy… or mix your own. Change it here any time.',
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
        child: Stack(children: [
          // Blocks taps everywhere but the pet (or the row).
          Positioned.fill(child: _HoleBarrier(hole: hole)),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _step == 0 ? 0 : 1,
                duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
                child: _step == 0 ? const SizedBox.expand() : CustomPaint(painter: _SpotlightPainter(hole, 20)),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _CardPlacer(card: at, above: _step == 0 ? null : hole.top, safe: pad),
              child: AnimatedSwitcher(
                duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
                layoutBuilder: (current, previous) => Stack(alignment: Alignment.bottomCenter, children: [...previous, if (current != null) current]),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(position: Tween(begin: const Offset(0, .06), end: Offset.zero).animate(a), child: child),
                ),
                child: card,
              ),
            ),
          ),
        ]),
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
      container: true,
      explicitChildNodes: true, // Skip and Next stay buttons of their own
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(cardRadius),
            border: Border.all(color: C.accent, width: 2),
            boxShadow: const [BoxShadow(color: C.shadow, offset: Offset(0, 6))],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              liveRegion: true,
              container: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(title, style: px(20, w: 700, color: C.accent, height: 1.15)),
                const SizedBox(height: 4),
                Text(body, style: px(15, color: C.ink, height: 1.35)),
              ]),
            ),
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

/// Puts the tip where the pet's card is, as wide as it: on top of it, or
/// just above [above] when that's set.
class _CardPlacer extends SingleChildLayoutDelegate {
  final Rect card;
  final double? above;
  final EdgeInsets safe;
  _CardPlacer({required this.card, required this.above, required this.safe});

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(minWidth: card.width, maxWidth: card.width, maxHeight: math.max(0, constraints.maxHeight - safe.vertical - 16));

  @override
  Offset getPositionForChild(Size size, Size tip) {
    final top = safe.top + 8;
    final bottom = above == null ? card.bottom + 6 : above! - 10;
    return Offset(card.left, math.max(top, bottom - tip.height));
  }

  @override
  bool shouldRelayout(_CardPlacer old) => old.card != card || old.above != above || old.safe != safe;
}
