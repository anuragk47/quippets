import 'dart:math';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app.dart';
import '../../core/models.dart';
import '../../core/tokens.dart';
import '../../stage/face.dart' show Mood;
import '../../stage/pet_stage.dart' show paintPetPose;
import '../../stage/raster.dart';
import '../../stage/scene.dart';
import '../../ui/kit.dart';
import '../../ui/pet_layout.dart' show PetLayout;

export '../../stage/face.dart' show Mood;

/// Colours the games share, from the design canvas.
abstract class G {
  static const right = Color(0xFF6EE7B7);
  static const rightBg = Color(0xFF1F5F49);
  static const near = Color(0xFFFFCF4A);
  static const nearBg = Color(0xFF5F4A14);
  static const wrong = Color(0xFFFF8FA3);
  static const wrongBg = Color(0xFF5C2540);
  static const mute = Color(0xFFB0A8CB);
  static const faint = Color(0xFF8F86B3);
  static const tile = Color(0xFF2F2752);
  static const card = Color(0xFF2A2349);
  static const teal = Color(0xFF4FD1C5);
  static const offBg = Color(0xFF3A3354);
  static const offInk = Color(0xFFB9B1D3);
}

/// What a pet is called in a puzzle: its kind, the same for everyone (a
/// nickname would make today's puzzle read differently on each phone).
String kindOf(String petId) {
  final n = Pp.reg.byId(petId)?.name ?? petId;
  return n == 'Ginger cat' ? 'Cat' : n;
}

bool calm(BuildContext context) => MediaQuery.of(context).disableAnimations;

/// A pet pulling a face, drawn on its own grid with hard pixels.
class MoodSprite extends StatelessWidget {
  final Pet pet;
  final String mood;
  final double size;
  final double opacity;
  const MoodSprite(this.pet, {super.key, this.mood = Mood.neutral, this.size = 48, this.opacity = 1});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Opacity(opacity: opacity, child: CustomPaint(painter: _MoodPainter(pet, mood))),
      );
}

class _MoodPainter extends CustomPainter {
  final Pet pet;
  final String mood;
  _MoodPainter(this.pet, this.mood);

  @override
  void paint(Canvas canvas, Size size) => paintMood(canvas, Offset.zero & size, pet, mood);

  @override
  bool shouldRepaint(covariant _MoodPainter old) => old.pet != pet || old.mood != mood;
}

final Map<String, Still> _moods = {};

/// Draws a pet with a face into [box], once per pet, face and size.
void paintMood(Canvas canvas, Rect box, Pet pet, String mood) {
  final n = max(pet.gridW, pet.gridH);
  final cell = max(1.0, (box.width / n).floorToDouble());
  final w = cell * pet.gridW, h = cell * pet.gridH;
  if (_moods.length > 300) {
    for (final s in _moods.values) {
      s.dispose();
    }
    _moods.clear();
  }
  final still = _moods.putIfAbsent('${pet.id}|$mood|$cell',
      () => Still.record(Size(w, h), (c) => paintPetPose(c, pet, cell, Offset(w / 2, h), mood, upright: true, signs: false)));
  canvas.save();
  canvas.translate((box.left + (box.width - w) / 2).roundToDouble(), (box.top + (box.height - h) / 2).roundToDouble());
  still.draw(canvas);
  canvas.restore();
}

/// Small pixel pictures in several colours: each character of [map] is a
/// square of the colour it stands for.
void paintArt(Canvas canvas, Rect box, List<String> map, Map<String, Color> colours) {
  final cw = box.width / map.first.length, ch = box.height / map.length;
  final p = Paint()..isAntiAlias = false;
  for (var y = 0; y < map.length; y++) {
    final row = map[y];
    var x = 0;
    while (x < row.length) {
      final c = colours[row[x]];
      var e = x + 1;
      while (e < row.length && row[e] == row[x]) {
        e++;
      }
      if (c != null) canvas.drawRect(Rect.fromLTRB(box.left + x * cw, box.top + y * ch, box.left + e * cw, box.top + (y + 1) * ch), p..color = c);
      x = e;
    }
  }
}

class PixArt extends StatelessWidget {
  final List<String> map;
  final Map<String, Color> colours;
  final double size;
  const PixArt(this.map, this.colours, {super.key, required this.size});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * map.first.length / map.length,
        height: size,
        child: CustomPaint(painter: _ArtPainter(map, colours)),
      );
}

class _ArtPainter extends CustomPainter {
  final List<String> map;
  final Map<String, Color> colours;
  _ArtPainter(this.map, this.colours);

  @override
  void paint(Canvas canvas, Size size) => paintArt(canvas, Offset.zero & size, map, colours);

  @override
  bool shouldRepaint(covariant _ArtPainter old) => old.map != map || old.colours != colours;
}

/// Text that gets smaller until it fits its box, so nothing is ever cut.
class FitText extends StatelessWidget {
  final String text;
  final double size;
  final double weight;
  final Color color;
  final double height;
  final int maxLines;
  final TextAlign align;
  const FitText(this.text, {super.key, required this.size, this.weight = 600, this.color = C.ink, this.height = 1.25, this.maxLines = 2, this.align = TextAlign.start});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scaler = MediaQuery.textScalerOf(context);
        final dir = Directionality.of(context);
        // Measured in the style it's drawn in: the inherited one adds letter spacing.
        final base = DefaultTextStyle.of(context).style;
        var fs = size;
        while (fs > 9) {
          final tp = TextPainter(
            text: TextSpan(text: text, style: base.merge(px(fs, w: weight, height: height))),
            textDirection: dir,
            textScaler: scaler,
            maxLines: maxLines,
          )..layout(maxWidth: box.maxWidth);
          // A single long word that has to break counts as not fitting.
          final fits = !tp.didExceedMaxLines && tp.height <= box.maxHeight && tp.minIntrinsicWidth <= box.maxWidth + .5;
          tp.dispose();
          if (fits) break;
          fs -= 1;
        }
        return Text(text, maxLines: maxLines, textAlign: align, style: px(fs, w: weight, color: color, height: height));
      });
}

/// What the pet says, in a bubble pointing left at it.
class SideBubble extends StatelessWidget {
  final String text;
  final double size;
  const SideBubble(this.text, {super.key, this.size = 17});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        CustomPaint(size: Size(size * .5, size), painter: _TailPainter(down: false)),
        Flexible(child: BubbleBox(text, size: size)),
      ]);
}

class BubbleBox extends StatelessWidget {
  final String text;
  final double size;
  final int maxLines;
  const BubbleBox(this.text, {super.key, this.size = 17, this.maxLines = 3});

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          padding: EdgeInsets.fromLTRB(size * .95, size * .55, size * .95, size * .65),
          decoration: BoxDecoration(color: C.bubble, borderRadius: BorderRadius.circular(size < 19 ? 12 : 14)),
          child: FitText(text, size: size, color: C.onBubble, maxLines: maxLines),
        ),
      );
}

/// The pixel tail of a bubble.
class BubbleTail extends StatelessWidget {
  final double width;
  const BubbleTail({super.key, this.width = 18});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(width, width / 2), painter: _TailPainter(down: true));
}

class _TailPainter extends CustomPainter {
  final bool down;
  _TailPainter({required this.down});

  @override
  void paint(Canvas canvas, Size size) => paintArt(
        canvas,
        Offset.zero & size,
        down ? const ['XXXXXX', '.XXXX.', '..XX..'] : const ['.X', 'XX', 'XX', '.X'],
        const {'X': C.bubble},
      );

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.down != down;
}

/// A tile, seat or key: a tap target with the games' own look, reachable by
/// keyboard and screen readers. With [bare] the parent handles touches
/// (dragging), and this only answers to keyboards and screen readers.
class TapTile extends StatefulWidget {
  final Widget child;
  final String label;
  final VoidCallback? onTap;
  final bool bare;
  final double radius;
  const TapTile({super.key, required this.child, required this.label, this.onTap, this.bare = false, this.radius = 14});

  @override
  State<TapTile> createState() => _TapTileState();
}

class _TapTileState extends State<TapTile> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final tap = widget.onTap;
    Widget w = widget.child;
    if (_focus) {
      w = Stack(clipBehavior: Clip.none, children: [
        w,
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(widget.radius), border: Border.all(color: C.ink, width: 3))),
          ),
        ),
      ]);
    }
    return Semantics(
      container: true,
      button: tap != null,
      enabled: tap != null,
      label: widget.label,
      excludeSemantics: true,
      onTap: tap,
      child: FocusableActionDetector(
        enabled: tap != null,
        mouseCursor: tap != null ? (widget.bare ? SystemMouseCursors.grab : SystemMouseCursors.click) : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            widget.onTap?.call();
            return null;
          }),
        },
        child: widget.bare || tap == null ? w : GestureDetector(behavior: HitTestBehavior.opaque, onTap: tap, child: w),
      ),
    );
  }
}

/// A rounded edge made of dashes, for empty spots.
class DashedEdge extends StatelessWidget {
  final Color color;
  final double radius;
  final Widget? child;
  const DashedEdge({super.key, required this.color, required this.radius, this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _DashPainter(color, radius), child: child);
}

class _DashPainter extends CustomPainter {
  final Color color;
  final double radius;
  _DashPainter(this.color, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1), Radius.circular(radius - 1)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in path.computeMetrics()) {
      final n = (m.length / 11).round();
      final step = m.length / n;
      for (var i = 0; i < n; i++) {
        canvas.drawPath(m.extractPath(i * step, i * step + step * .55), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter old) => old.color != color || old.radius != radius;
}

/// The little square on a tile's corner: a tick, a swap, an exclamation mark.
class CornerMark extends StatelessWidget {
  final String icon;
  final Color color;
  final double size;
  const CornerMark(this.icon, this.color, {super.key, this.size = 20});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * .35)),
        child: PxIcon(icon, size: (size * .55).roundToDouble(), color: C.bg),
      );
}

/// Pops, shakes or bobs its child. [run] changing starts a pop or shake.
class Jiggle extends StatefulWidget {
  final Widget child;
  final JiggleKind kind;

  /// Plays (again) whenever this changes to something other than null.
  final Object? run;

  /// A bobbing pet's head start, so a row of them doesn't move as one.
  final double phase;
  const Jiggle({super.key, required this.child, required this.kind, this.run, this.phase = 0});

  @override
  State<Jiggle> createState() => _JiggleState();
}

enum JiggleKind { pop, shake, burp, bob, none }

class _JiggleState extends State<Jiggle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _length);

  Duration get _length => Duration(
      milliseconds: switch (widget.kind) { JiggleKind.pop => 280, JiggleKind.shake => 300, JiggleKind.burp => 400, _ => 1400 });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _go(first: true);
  }

  @override
  void didUpdateWidget(Jiggle old) {
    super.didUpdateWidget(old);
    if (old.kind != widget.kind || old.run != widget.run) _go();
  }

  void _go({bool first = false}) {
    _c.duration = _length;
    if (calm(context) || widget.kind == JiggleKind.none) {
      _c
        ..stop()
        ..value = 0;
    } else if (widget.kind == JiggleKind.bob) {
      if (!_c.isAnimating) _c.repeat();
    } else if (widget.run != null && !first) {
      _c.forward(from: 0);
    } else if (!first) {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _c.value;
          final idle = !_c.isAnimating;
          var m = Matrix4.identity();
          if (!idle) {
            switch (widget.kind) {
              case JiggleKind.pop:
                final s = t < .6 ? .1 + (1.12 - .1) * (t / .6) : 1.12 - .12 * ((t - .6) / .4);
                m = Matrix4.diagonal3Values(1, s, 1);
              case JiggleKind.shake:
                m = Matrix4.translationValues(sin(t * pi * 4) * 5 * (1 - t), 0, 0);
              case JiggleKind.burp:
                final s = sin(t * pi * 2) * .12 * (1 - t);
                m = Matrix4.diagonal3Values(1 + s, 1 - s, 1);
              case JiggleKind.bob:
                m = Matrix4.translationValues(0, ((t + widget.phase) % 1) < .5 ? 0 : -6, 0);
              case JiggleKind.none:
                break;
            }
          }
          return Transform(transform: m, alignment: Alignment.center, child: child);
        },
      );
}

/// A pet's habitat, standing still, with its floor's edge at [horizon].
class SceneView extends StatelessWidget {
  final String habitat;
  final double horizon;
  const SceneView({super.key, required this.habitat, this.horizon = .74});

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(painter: _ScenePicture(habitat, horizon, sceneDaylight())));
}

class _ScenePicture extends CustomPainter {
  final String habitat;
  final double horizon, daylight;
  _ScenePicture(this.habitat, this.horizon, this.daylight);

  @override
  void paint(Canvas canvas, Size size) {
    (SceneFx()
          ..rasterize = false
          ..step(0, 0, size, habitat, horizon, true, daylight))
        .paint(canvas, size, habitat, daylight, 0, reduce: true);
  }

  @override
  bool shouldRepaint(covariant _ScenePicture old) => old.habitat != habitat || old.horizon != horizon || old.daylight != daylight;
}

/// A yellow or quiet button inside a game.
class GameButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final double height;
  final String? icon;
  final Color color, ink;
  final double weight;
  final double size;
  const GameButton(this.label, {super.key, this.onTap, this.height = 52, this.icon, this.color = G.tile, this.ink = C.ink, this.weight = 600, this.size = 16});

  /// The main action: yellow when it can be used, grey when not.
  const GameButton.main(this.label, {super.key, this.onTap, this.height = 52, this.icon, bool on = true})
      : color = on ? C.accent : G.offBg,
        ink = on ? C.onAccent : G.offInk,
        weight = 700,
        size = 17;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        height: height,
        radius: 18,
        color: color,
        pressedColor: color == C.accent ? const Color(0xFFF0BD34) : C.raisedPressed,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        semanticLabel: label.replaceAll(' · ', ', '),
        child: ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[PxIcon(icon!, size: 18, color: ink), const SizedBox(width: 9)],
              Text(label, maxLines: 1, style: px(size, w: weight, color: ink)),
            ]),
          ),
        ),
      );
}

// ---------- the page every game sits in ----------

/// How a game is laid out for a window.
enum GameShape {
  /// One column: phones, the closed iPhone Duo, tablets held upright.
  stacked,

  /// The pet's side and the playing side: desktop, tablets, the open Duo.
  beside,

  /// iPhone Duo held upright: a half above the fold and one below.
  fold,
}

/// One way to lay a game out, at its natural size.
class GameLayout {
  final Size size;

  /// How much taller it can get to fill a tall screen.
  final double grow;
  final Widget Function(double extra) build;
  const GameLayout(this.size, this.build, {this.grow = 0});

  /// Two halves either side of the middle (a fold, if there is one).
  factory GameLayout.beside({required Size left, required Size right, required double gap, required Widget Function() leftSide, required Widget Function() rightSide}) {
    final half = max(left.width, right.width);
    return GameLayout(
      Size(half * 2 + gap, max(left.height, right.height)),
      (_) => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: Align(alignment: Alignment.centerRight, child: SizedBox.fromSize(size: left, child: leftSide()))),
        SizedBox(width: gap),
        Expanded(child: Align(alignment: Alignment.centerLeft, child: SizedBox.fromSize(size: right, child: rightSide()))),
      ]),
    );
  }
}

/// Every layout a game has. Largest first; the first that fits is used, and
/// if none does, the closest one is scaled down.
class GameLayouts {
  final List<GameLayout> stacked, beside;

  /// Above and below the fold.
  final (GameLayout, GameLayout) fold;
  const GameLayouts({required this.stacked, required this.beside, required this.fold});
}

/// A game's page: back, its name and how to play, then the game laid out for
/// this window.
class GamePage extends StatelessWidget {
  final String title;
  final VoidCallback onHelp;
  final GameLayouts layouts;

  /// A real keyboard, while no sheet is open. True if the key did something.
  /// [free]: no button has the focus, so Enter isn't meant for one.
  final bool Function(KeyEvent e, bool free)? onKey;
  const GamePage({super.key, required this.title, required this.onHelp, required this.layouts, this.onKey});

  /// The character typed, or null for shortcuts like Ctrl+R.
  static String? typed(KeyEvent e) {
    final k = HardwareKeyboard.instance;
    if (k.isControlPressed || k.isMetaPressed || k.isAltPressed) return null;
    final c = (e.character ?? e.logicalKey.keyLabel).toLowerCase();
    return c.length == 1 ? c : null;
  }

  static GameShape shapeOf(Size s, {required bool web}) {
    if (s.width > s.height * 1.15) return GameShape.beside;
    final r = s.height / s.width;
    if (!web && s.width >= 600 && s.width < 740 && r > 1.35 && r < 1.5) return GameShape.fold;
    return GameShape.stacked;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size, pad = mq.viewPadding;
    final shape = shapeOf(size, web: kIsWeb);
    final big = size.width >= 800 && size.height >= 700;
    // iPhone Duo's camera is at the top right of its small screen. Usually
    // the safe area keeps the whole strip under it clear.
    final duo = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS && size.width >= 440 && size.width < 600 && size.height < 720;
    final top = duo ? pad.top : pad.top + (pad.top > 50 ? 3 : (big ? 12 : (kIsWeb ? 14 : 8)));
    final side = big ? 32.0 : 16.0;
    final bodyTop = top + 44 + (big ? 16 : (size.height < 800 ? 8 : 12));
    final bottom = max(pad.bottom, big ? 24.0 : 12.0);
    final area = Rect.fromLTRB(pad.left + side, bodyTop, size.width - pad.right - side, size.height - bottom);
    final page = Scaffold(
      backgroundColor: C.bg,
      resizeToAvoidBottomInset: false,
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.12,
        child: Stack(children: [
          Positioned(
            left: pad.left + side,
            right: pad.right + side + (duo && !PetLayout.hasStrip(pad) ? 58 : 0),
            top: top,
            height: 44,
            child: Row(children: [
              _Round(icon: 'back', label: 'Back to Play', onTap: () => Navigator.of(context).maybePop()),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(big ? 28 : 22, w: 700, color: C.accent, height: 1)),
                ),
              ),
              _Round(text: '?', label: 'How to play', onTap: onHelp),
            ]),
          ),
          if (shape == GameShape.fold) ...[
            _half(Rect.fromLTRB(area.left, area.top, area.right, size.height / 2 - 14), layouts.fold.$1),
            _half(Rect.fromLTRB(area.left, size.height / 2 + 14, area.right, area.bottom), layouts.fold.$2),
          ] else
            _half(area, _pick(shape == GameShape.beside ? layouts.beside : layouts.stacked, area.size), high: shape == GameShape.stacked),
        ]),
      ),
    );
    final key = onKey;
    if (key == null) return page;
    return Focus(
      autofocus: true,
      onKeyEvent: (node, e) => e is! KeyUpEvent && key(e, node.hasPrimaryFocus) ? KeyEventResult.handled : KeyEventResult.ignored,
      child: page,
    );
  }

  static double _scale(GameLayout l, Size s) => min(s.width / l.size.width, s.height / l.size.height);

  static GameLayout _pick(List<GameLayout> all, Size s) {
    for (final l in all) {
      if (_scale(l, s) >= 1) return l;
    }
    return all.reduce((a, b) => _scale(b, s) > _scale(a, s) ? b : a);
  }

  /// [high]: with room to spare, nearer the top than the middle.
  static Widget _half(Rect at, GameLayout l, {bool high = false}) {
    final fits = _scale(l, at.size) >= 1;
    final extra = fits ? min(l.grow, at.height - l.size.height) : 0.0;
    final child = SizedBox(width: l.size.width, height: l.size.height + extra, child: l.build(extra));
    return Positioned.fromRect(
      rect: at,
      child: Align(
        alignment: Alignment(0, high ? -.6 : 0),
        child: fits ? child : FittedBox(child: child),
      ),
    );
  }
}

class _Round extends StatelessWidget {
  final String? icon, text;
  final String label;
  final VoidCallback onTap;
  const _Round({this.icon, this.text, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44,
        child: Pressable(
          onTap: onTap,
          height: 44,
          radius: 22,
          flat: true,
          padding: EdgeInsets.zero,
          semanticLabel: label,
          child: ExcludeSemantics(child: icon != null ? PxIcon(icon!, size: 18) : Text(text!, style: px(22, w: 700, height: 1))),
        ),
      );
}

/// What shows when a game is over, where its controls were.
class ResultCard extends StatelessWidget {
  final String title, sub;
  final bool won;
  final VoidCallback onShare;
  const ResultCard({super.key, required this.title, required this.sub, required this.won, required this.onShare});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          decoration: floating(cardRadius),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: px(24, w: 700, color: won ? G.right : C.accent, height: 1.1))),
                const SizedBox(height: 3),
                FittedBox(fit: BoxFit.scaleDown, child: Text(sub, style: px(14, color: G.mute, height: 1.2))),
              ]),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: GameButton.main('Share', icon: 'share', onTap: onShare)),
              const SizedBox(width: 8),
              Expanded(child: GameButton('More games', size: 17, onTap: () => Navigator.of(context).maybePop())),
            ]),
          ]),
        ),
      );
}

/// Where the result goes: the middle of the space the controls had.
class ResultSlot extends StatelessWidget {
  final double width;
  final Widget card;
  const ResultSlot({super.key, required this.width, required this.card});

  @override
  Widget build(BuildContext context) => Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: width, child: card)));
}

/// One line of a how-to-play sheet: a picture, what it is, what it means.
class HelpRow extends StatelessWidget {
  final Widget picture;
  final String title, text;
  const HelpRow({super.key, required this.picture, required this.title, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          ExcludeSemantics(child: picture),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: px(17, w: 700, height: 1.2)),
              const SizedBox(height: 2),
              Text(text, style: px(14, color: G.mute, height: 1.3)),
            ]),
          ),
        ]),
      );
}

/// How to play: an intro, a few [HelpRow]s and maybe a last word.
Future<void> showHowTo(BuildContext context, {required String title, required String intro, required List<Widget> rows, String? outro, required String button}) =>
    showPxSheet<void>(
      context,
      title: title,
      body: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(intro, style: px(16, height: 1.4)),
        const SizedBox(height: 18),
        ...rows,
        if (outro != null) Text(outro, style: px(14, color: G.mute, height: 1.35)),
      ]),
      footer: (ctx) => PrimaryButton(button, onTap: () => Navigator.of(ctx).pop()),
    );
