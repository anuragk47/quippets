import 'dart:async' show Timer, scheduleMicrotask;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/press.dart';
import '../core/tokens.dart';
import '../stage/raster.dart';

/// Pressable surface with the press-edge: inset bottom edge that shrinks
/// and content that moves down 2px while pressed.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final Color pressedColor;
  final double radius;
  final EdgeInsets padding;
  final double? height;
  final Border? border;
  final String? semanticLabel;
  final bool selected;

  /// No edge underneath: a tap target that isn't a raised button.
  final bool flat;

  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.color = C.raised,
    this.pressedColor = C.raisedPressed,
    this.radius = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    this.height,
    this.border,
    this.semanticLabel,
    this.selected = false,
    this.flat = false,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: pressActions(() => widget.onTap?.call()),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: enabled
              ? (_) {
                  setState(() => _down = false);
                  widget.onTap?.call();
                }
              : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 60),
            height: widget.height,
            padding: widget.padding,
            transform: Matrix4.translationValues(0, _down ? 2 : 0, 0),
            decoration: BoxDecoration(
              color: _down ? widget.pressedColor : widget.color,
              borderRadius: BorderRadius.circular(widget.radius),
              border: _focus ? Border.all(color: C.accent, width: 3) : widget.border,
              boxShadow: enabled && !widget.flat ? [BoxShadow(color: C.edge, offset: Offset(0, _down ? 1 : 3))] : null,
            ),
            alignment: Alignment.center,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Widget? icon;
  final double height;
  final bool leading; // icon + label from the left edge instead of centred
  final double radius;
  const PrimaryButton(this.label, {super.key, this.onTap, this.icon, this.height = 56, this.leading = false, this.radius = 18});

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Pressable(
      onTap: onTap,
      height: height,
      radius: radius,
      color: on ? C.accent : C.disabled,
      pressedColor: const Color(0xFFF0BD34),
      padding: EdgeInsets.symmetric(horizontal: leading ? 18 : 16),
      child: Row(mainAxisSize: leading ? MainAxisSize.max : MainAxisSize.min, children: [
        if (icon != null) ...[icon!, SizedBox(width: leading ? 12 : 8)],
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: px(17, w: 700, color: on ? C.onAccent : C.onDisabled))),
      ]),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final double height;
  final Widget? icon;
  final double radius;
  const SecondaryButton(this.label, {super.key, this.onTap, this.height = 48, this.icon, this.radius = 18});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        height: height,
        radius: radius,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[icon!, const SizedBox(width: 8)],
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: px(15, w: 600))),
        ]),
      );
}

/// Chip. [accent] = yellow selection (filters), otherwise sky (modes).
class PxChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool accent;
  final Color? dot;
  const PxChip(this.label, {super.key, required this.selected, required this.onTap, this.accent = true, this.dot});

  @override
  Widget build(BuildContext context) {
    final bg = selected ? (accent ? C.accent : C.sky) : C.raised;
    final fg = selected ? (accent ? C.onAccent : C.onSky) : C.ink;
    return Pressable(
      onTap: onTap,
      height: 36,
      radius: 10,
      selected: selected,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      color: bg,
      pressedColor: selected ? bg : C.raisedPressed,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot != null) ...[Container(width: 6, height: 6, color: dot), const SizedBox(width: 6)],
        Text(label, style: px(14, w: 600, color: fg)),
      ]),
    );
  }
}

/// Horizontal tabs with a pixel underline; scrolls sideways when there
/// are more tabs than fit.
class PxTabs extends StatefulWidget {
  final List<(String, String)> tabs; // (key, label)
  final String selected;
  final ValueChanged<String> onSelect;
  const PxTabs({super.key, required this.tabs, required this.selected, required this.onSelect});

  @override
  State<PxTabs> createState() => _PxTabsState();
}

class _PxTabsState extends State<PxTabs> {
  final Map<String, GlobalKey> _keys = {};

  @override
  void didUpdateWidget(PxTabs old) {
    super.didUpdateWidget(old);
    // Swiping can select a tab that's scrolled out of view; bring it in.
    if (old.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[widget.selected]?.currentContext;
        if (ctx == null || !mounted) return;
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.5,
          duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.raised, width: 2))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (key, label) in widget.tabs)
            Semantics(
              key: _keys.putIfAbsent(key, () => GlobalKey()),
              selected: key == selected,
              button: true,
              child: InkWell(
                onTap: () => widget.onSelect(key),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: IntrinsicWidth(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                      Text(label,
                          textAlign: TextAlign.center,
                          style: px(15, w: key == selected ? 700 : 500, color: key == selected ? C.accent : C.mute)),
                      const SizedBox(height: 8),
                      Container(height: 3, color: key == selected ? C.accent : Colors.transparent),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A pet's name on one line, drawn smaller when it's too long for its spot
/// ("Gingerbread man") instead of being cut.
class FitName extends StatelessWidget {
  final String name;
  final TextStyle style;
  const FitName(this.name, {super.key, required this.style});

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(name, maxLines: 1, softWrap: false, style: style));
}

/// Draws a pet's 16x16 grid with hard pixels at a whole-number scale.
class PetSprite extends StatelessWidget {
  final Pet pet;
  final double size;
  final double opacity;
  const PetSprite(this.pet, {super.key, this.size = 48, this.opacity = 1});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _SpritePainter(pet, opacity)),
      );
}

class _SpritePainter extends CustomPainter {
  final Pet pet;
  final double opacity;
  _SpritePainter(this.pet, this.opacity);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = (size.width / pet.gridW).floorToDouble().clamp(1.0, 100.0).toDouble();
    final ox = ((size.width - cell * pet.gridW) / 2).roundToDouble();
    final oy = ((size.height - cell * pet.gridH) / 2).roundToDouble();
    canvas.save();
    canvas.translate(ox, oy);
    _still(pet, cell, opacity).draw(canvas);
    canvas.restore();
  }

  // Each sprite size drawn once (as an image on the web) and reused, so a grid
  // of 35 pets isn't ~5,000 squares every frame.
  static final Map<String, Still> _cache = {};
  static Still _still(Pet pet, double cell, double opacity) {
    final a = (255 * opacity).round();
    return _cache.putIfAbsent('${pet.id}|$cell|$a', () {
      if (_cache.length > 400) {
        for (final v in _cache.values) {
          v.dispose();
        }
        _cache.clear();
      }
      return Still.record(Size(cell * pet.gridW, cell * pet.gridH), (canvas) {
        final p = Paint()..isAntiAlias = false;
        for (final c in pet.cells) {
          p.color = c.color.withAlpha(a);
          canvas.drawRect(Rect.fromLTWH(c.x * cell, c.y * cell, cell, cell), p);
        }
      });
    });
  }

  @override
  bool shouldRepaint(covariant _SpritePainter old) => old.pet != pet || old.opacity != opacity;
}

/// Tiny pixel icons drawn from 8x8 masks so they match the art.
class PxIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  const PxIcon(this.name, {super.key, this.size = 20, this.color = C.ink});

  static const masks = <String, List<String>>{
    'star': ['...XX...', '...XX...', 'XXXXXXXX', '.XXXXXX.', '..XXXX..', '.XXXXXX.', '.XX..XX.', 'XX....XX'],
    'gear': ['..XXXX..', '.XX..XX.', 'XX.XX.XX', 'X.X..X.X', 'X.X..X.X', 'XX.XX.XX', '.XX..XX.', '..XXXX..'],
    'grid': ['XXX..XXX', 'XXX..XXX', 'XXX..XXX', '........', '........', 'XXX..XXX', 'XXX..XXX', 'XXX..XXX'],
    'plus': ['...XX...', '...XX...', '...XX...', 'XXXXXXXX', 'XXXXXXXX', '...XX...', '...XX...', '...XX...'],
    'pencil': ['.....XX.', '....XXXX', '...XXXX.', '..XXXX..', '.XXXX...', 'XXXX....', 'XXX.....', 'XX......'],
    'back': ['...X....', '..XX....', '.XXXXXXX', 'XXXXXXXX', '.XXXXXXX', '..XX....', '...X....', '........'],
    'chevron': ['..X.....', '..XX....', '...XX...', '....XX..', '...XX...', '..XX....', '..X.....', '........'],
    'phone': ['.XXXXXX.', '.X....X.', '.X....X.', '.X....X.', '.X....X.', '.X....X.', '.XXXXXX.', '.XXX.XX.'],
    'download': ['...XX...', '...XX...', '...XX...', '.XXXXXX.', '..XXXX..', '...XX...', 'X......X', 'XXXXXXXX'],
    'globe': ['..XXXX..', '.XX..XX.', 'X.X..X.X', 'XXXXXXXX', 'X.X..X.X', 'XXXXXXXX', '.XX..XX.', '..XXXX..'],
    'restart': ['..XXXX.X', '.X....XX', 'X....XXX', 'X.......', 'X.......', 'X......X', '.X....X.', '..XXXX..'],
    'flake': ['X..X..X.', '.X.X.X..', '..XXX...', 'XXXXXXX.', '..XXX...', '.X.X.X..', 'X..X..X.', '........'],
    'share': ['...XX...', '..XXXX..', '.XXXXXX.', '...XX...', 'X..XX..X', 'X......X', 'X......X', 'XXXXXXXX'],
    // Claude's mascot, from the SVG Anurag shared (16x10).
    'claude': ['..XXXXXXXXXXXX..', '..XXXXXXXXXXXX..', '..XX.XXXXXX.XX..', '..XX.XXXXXX.XX..', 'XXXXXXXXXXXXXXXX', 'XXXXXXXXXXXXXXXX', '..XXXXXXXXXXXX..', '..XXXXXXXXXXXX..', '...X.X....X.X...', '...X.X....X.X...'],
    'heart': ['........', '.XX..XX.', 'XXXXXXXX', 'XXXXXXXX', 'XXXXXXXX', '.XXXXXX.', '..XXXX..', '...XX...'],
    'check': ['........', '.......X', '......XX', 'X....XX.', 'XX..XX..', '.XXXX...', '..XX....', '........'],
    // For the games in Play.
    'swap': ['..X.....', '.XXXXXX.', '.XXXXXX.', '..X.....', '.....X..', '.XXXXXX.', '.XXXXXX.', '.....X..'],
    'del': ['........', '..XXXXXX', '.XX.XX.X', 'XXXX..XX', 'XXXX..XX', '.XX.XX.X', '..XXXXXX', '........'],
    'nose': ['........', '..XXXX..', '.XXXXXX.', 'XX.XX.XX', 'XX.XX.XX', '.XXXXXX.', '..XXXX..', '........'],
    'belt': ['..XXXX..', '..X..X..', '..X..X..', '.XXXXXX.', '.XXXXXX.', '.XXXXXX.', '.XXXXXX.', '.XXXXXX.'],
    'wheel': ['..XXXX..', '.X....X.', 'X......X', 'XXXXXXXX', 'X.XXXX.X', 'X..XX..X', '.X.XX.X.', '..XXXX..'],
    'bang': ['...XX...', '...XX...', '...XX...', '...XX...', '...XX...', '........', '...XX...', '...XX...'],
    'burp': ['........', '...XXX..', '..XXXXX.', '.XXXXXXX', 'XXXXXXXX', 'XXXXXXXX', '.XXXXXX.', '........'],
    'again': ['.XXXXX..', 'XXXXXXX.', '.X....X.', '.....XXX', 'XXX.....', '.X....X.', '.XXXXXXX', '..XXXXX.'],
    'pad': ['..........', '..........', '.XXXXXXXX.', 'XX.XXXX.XX', 'X...XXXXXX', 'XX.XXX.XXX', 'XXX....XXX', 'XX......XX', '..........', '..........'],
    'close': ['X......X', '.X....X.', '..X..X..', '...XX...', '...XX...', '..X..X..', '.X....X.', 'X......X'],
  };

  /// [size] is the height; wide masks get wider.
  @override
  Widget build(BuildContext context) {
    final m = masks[name] ?? masks['plus']!;
    return SizedBox(
      width: size * m.first.length / m.length,
      height: size,
      child: CustomPaint(painter: _MaskPainter(m, color)),
    );
  }
}

class _MaskPainter extends CustomPainter {
  final List<String> mask;
  final Color color;
  _MaskPainter(this.mask, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.height / mask.length;
    final p = Paint()
      ..color = color
      ..isAntiAlias = false;
    for (var y = 0; y < mask.length; y++) {
      for (var x = 0; x < mask[y].length; x++) {
        if (mask[y][x] == 'X') canvas.drawRect(Rect.fromLTWH(x * c, y * c, c, c), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MaskPainter old) => old.color != color || old.mask != mask;
}

// ---------- feedback ----------

OverlayEntry? _toastEntry;
Timer? _toastTimer;

/// A short message at the top of the screen, clear of the navigation pill.
void toast(BuildContext context, String msg) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _toastTimer?.cancel();
  _toastEntry?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) {
      final mq = MediaQuery.of(context);
      return Positioned(
        top: kIsWeb ? 64 : mq.padding.top + 8,
        left: 20 + mq.padding.left,
        right: 20 + mq.padding.right,
        child: IgnorePointer(
          child: Center(
            child: Semantics(
              liveRegion: true,
              container: true,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: mq.disableAnimations ? 1 : 0, end: 1),
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, -8 * (1 - v)), child: child)),
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      color: C.bubble,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 4))],
                    ),
                    child: Text(msg, textAlign: TextAlign.center, style: px(14, color: C.onBubble, height: 1.35)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  _toastEntry = entry;
  overlay.insert(entry);
  _toastTimer = Timer(const Duration(seconds: 3), () {
    if (_toastEntry == entry) {
      entry.remove();
      _toastEntry = null;
    }
  });
}

/// Bottom sheet on phones, centred dialog on wide screens.
///
/// On phones the body scrolls inside the sheet when it's taller than the
/// screen. Pulling down while the body is scrolled to the top drags the whole
/// sheet and lets go past a threshold to close it, like the handle does.
/// The sheet floats: there's a gap between it and every edge of the screen,
/// and above the keyboard.
///
/// [footer], if given, stays pinned under the scroll (e.g. a Done button).
/// [trailing] sits at the right of the title. [side] is the space left and
/// right of everything. [maxText] caps large text where rows must stay rows.
Future<T?> showPxSheet<T>(BuildContext context,
    {required String title, required Widget Function(BuildContext) body, Widget Function(BuildContext)? footer, Widget? trailing, double side = 26, double maxText = double.infinity}) {
  final wide = MediaQuery.of(context).size.width >= 900;
  Widget content(BuildContext ctx, {ScrollPhysics? physics}) {
    const bottom = 26.0;
    // Phones on their side: nothing is pinned, or the list would have no room.
    final pinned = footer != null && MediaQuery.of(ctx).size.height >= 500;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxText,
      child: Padding(
        padding: EdgeInsets.fromLTRB(side, 12, side, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!wide)
              Center(child: Container(width: 40, height: 5, margin: const EdgeInsets.only(bottom: 18), decoration: BoxDecoration(color: C.quietEdge, borderRadius: BorderRadius.circular(3)))),
            if (trailing == null)
              Text(title, style: px(24, w: 700, color: C.accent, height: 1.1))
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(children: [
                  Expanded(child: Text(title, style: px(24, w: 700, color: C.accent, height: 1.1))),
                  trailing,
                  if (wide) const CloseSheet(),
                ]),
              ),
            const SizedBox(height: 18),
            Flexible(
              child: SingleChildScrollView(
                physics: physics,
                padding: EdgeInsets.only(bottom: pinned ? 18 : bottom),
                child: footer == null || pinned
                    ? body(ctx)
                    : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [body(ctx), const SizedBox(height: 18), footer(ctx)]),
              ),
            ),
            if (pinned)
              Container(
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.raised))),
                padding: const EdgeInsets.only(top: 14, bottom: bottom),
                child: footer(ctx),
              ),
          ],
        ),
      ),
    );
  }

  if (wide) {
    // Open iPhone Duo: on the right page with the card, clear of the fold.
    final mq = MediaQuery.of(context);
    final duo = !kIsWeb && mq.size.height >= 600 && mq.size.height < 740 && mq.size.width > mq.size.height * 1.3;
    return showDialog<T>(
      context: context,
      barrierColor: C.scrim,
      builder: (ctx) => Dialog(
        backgroundColor: C.bg,
        alignment: duo ? Alignment.centerRight : Alignment.center,
        // The dialog already keeps clear of the safe area.
        insetPadding: duo ? EdgeInsets.fromLTRB(40, 24, math.max(6, 90 - mq.padding.right), 24) : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(cardRadius), side: const BorderSide(color: C.surfaceEdge)),
        // Without this, the title and the button at the bottom melt into the
        // dialog itself, where screen readers can't reach them.
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: duo ? 368 : 480), child: Padding(padding: const EdgeInsets.only(top: 16), child: content(ctx))),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    // Tall sheets stop below the status bar and scroll inside.
    useSafeArea: true,
    constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.of(context).size.height * .92),
    // The sheet paints its own background (in _PullToClose) so the whole
    // thing moves when it's pulled down from inside the scroll.
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: C.scrim,
    builder: (ctx) => _PullToClose(builder: (physics) => content(ctx, physics: physics)),
  );
}

/// The × at the top right of a pop-up.
class CloseSheet extends StatelessWidget {
  const CloseSheet({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Pressable(
          onTap: () => Navigator.of(context).maybePop(),
          height: 44,
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          color: Colors.transparent,
          flat: true,
          semanticLabel: 'Close',
          child: const PxIcon('close', size: 14, color: C.mute),
        ),
      );
}

/// The sheet's background, plus pull-down-to-close from inside its scroll.
class _PullToClose extends StatefulWidget {
  final Widget Function(ScrollPhysics physics) builder;
  const _PullToClose({required this.builder});

  @override
  State<_PullToClose> createState() => _PullToCloseState();
}

class _PullToCloseState extends State<_PullToClose> with SingleTickerProviderStateMixin {
  /// How far the sheet is pulled down, in logical pixels.
  double _dy = 0;
  bool _closing = false;
  late final _PullDownPhysics _physics = _PullDownPhysics(this);
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))
    ..addListener(() => setState(() => _dy = _backFrom * (1 - Curves.easeOutCubic.transform(_back.value))));
  double _backFrom = 0;

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  /// Takes a drag delta from the scroll (positive = finger moving down) and
  /// returns what's left for the scroll to use.
  double _takeDrag(ScrollMetrics m, double offset) {
    if (_closing) return 0;
    if (offset > 0 && m.pixels <= m.minScrollExtent) {
      _back.stop();
      setState(() => _dy += offset);
      return 0;
    }
    if (offset < 0 && _dy > 0) {
      final used = math.min(_dy, -offset);
      setState(() => _dy -= used);
      return offset + used;
    }
    return offset;
  }

  /// Called when a drag ends. True when the pull is handled here.
  /// [velocity] is in scroll units: negative = finger flung down.
  bool _release(double velocity) {
    if (_dy <= 0 || _closing) return false;
    final close = _dy > 96 || velocity < -500;
    scheduleMicrotask(() {
      if (!mounted) return;
      if (close) {
        _closing = true;
        Navigator.of(context).maybePop();
      } else {
        _backFrom = _dy;
        _back.forward(from: 0);
      }
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // 10 from the edges on phones, 24 from the bottom on bigger screens. A
    // gesture bar fits in that gap; a tall system bar doesn't.
    final gap = mq.size.width < 600 ? 10.0 : 24.0;
    final below = math.max(mq.viewInsets.bottom, mq.viewPadding.bottom > 40 ? mq.viewPadding.bottom : 0.0);
    return Transform.translate(
      offset: Offset(0, _dy),
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 10, 10, gap + below),
        child: DecoratedBox(
          decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(cardRadius), border: Border.all(color: C.surfaceEdge)),
          child: ClipRRect(borderRadius: BorderRadius.circular(cardRadius), child: widget.builder(_physics)),
        ),
      ),
    );
  }
}

/// Clamping scroll that hands downward pulls at the top to [_PullToClose].
/// Same on every platform, so iOS doesn't bounce the content instead.
class _PullDownPhysics extends ClampingScrollPhysics {
  final _PullToCloseState sheet;
  const _PullDownPhysics(this.sheet, {super.parent});

  @override
  _PullDownPhysics applyTo(ScrollPhysics? ancestor) => _PullDownPhysics(sheet, parent: const RangeMaintainingScrollPhysics());

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      sheet._takeDrag(position, super.applyPhysicsToUserOffset(position, offset));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if (sheet._release(velocity)) return null;
    return super.createBallisticSimulation(position, velocity);
  }
}

// ---------- get the app ----------

Future<void> openStore(BuildContext context, String? url) async {
  if (url == null) {
    toast(context, 'Coming soon. The apps are on their way!');
    return;
  }
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'Couldn\'t open the store.');
}

class StoreButtons extends StatelessWidget {
  final bool compact;
  final bool stacked;
  final bool fill; // side by side, sharing the full width
  final double radius;
  final VoidCallback? onAndroid; // also called when the Android button is tapped
  const StoreButtons({super.key, this.compact = false, this.stacked = false, this.fill = false, this.radius = 12, this.onAndroid});

  @override
  Widget build(BuildContext context) {
    Widget b(String store, String sub, String? url, [VoidCallback? also, VoidCallback? instead]) => Pressable(
          onTap: () {
            also?.call();
            if (instead != null) {
              instead();
            } else {
              openStore(context, url);
            }
          },
          height: compact ? 40 : 52,
          radius: radius,
          color: C.ink,
          pressedColor: const Color(0xFFDCD6EA),
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
          semanticLabel: url == null ? '$store app. Coming soon' : '$sub $store',
          child: Row(mainAxisSize: stacked || fill ? MainAxisSize.max : MainAxisSize.min, children: [
            PxIcon('download', size: compact ? 14 : 16, color: C.onBubble),
            SizedBox(width: compact ? 8 : 12),
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!compact) Text(url == null ? 'Coming soon' : sub, style: px(11, color: C.onBubbleMute)),
              Text(store, style: px(compact ? 14 : 16, w: 700, color: C.onBubble)),
            ]),
          ]),
        );
    final a = StoreLinks.androidBeta
        ? b('Android', 'Join the beta on', StoreLinks.android, onAndroid, () => openStore(context, Uri.base.resolve(StoreLinks.androidBetaGuide).toString()))
        : b('Android', 'Get it on', StoreLinks.android, onAndroid);
    final i = b('iOS', 'Download for', StoreLinks.ios);
    if (stacked) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 10), i]);
    }
    if (fill) return Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: i)]);
    return Row(mainAxisSize: MainAxisSize.min, children: [a, const SizedBox(width: 8), i]);
  }
}

void showGetApp(BuildContext context) {
  showPxSheet<void>(
    context,
    title: 'Get the app',
    body: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Put your pets on your home screen as widgets and boop them without opening anything.', style: px(15, color: C.mute, height: 1.4)),
      const SizedBox(height: 16),
      const StoreButtons(stacked: true),
    ]),
  );
}

class SwitchRow extends StatelessWidget {
  final String label;
  final String? help;
  final bool value;
  final ValueChanged<bool> onChanged;
  const SwitchRow({super.key, required this.label, this.help, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: px(16)),
                if (help != null) Text(help!, style: px(13, color: C.mute)),
              ]),
            ),
            const SizedBox(width: 12),
            Semantics(toggled: value, child: PxSwitch(value: value)),
          ]),
        ),
      ),
    );
  }
}

/// A squarish toggle: a lightly rounded track and a square knob that slides
/// across. Blocky like the rest of the UI, but not stepped pixel art.
class PxSwitch extends StatelessWidget {
  final bool value;
  const PxSwitch({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    final d = Duration(milliseconds: MediaQuery.of(context).disableAnimations ? 0 : 160);
    return AnimatedContainer(
      duration: d,
      curve: Curves.easeOutCubic,
      width: 50,
      height: 28,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: value ? C.accent : C.line,
        borderRadius: BorderRadius.circular(6),
      ),
      child: AnimatedAlign(
        duration: d,
        curve: Curves.easeOutCubic,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: C.ink,
            borderRadius: BorderRadius.circular(4),
            boxShadow: const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 2))],
          ),
        ),
      ),
    );
  }
}

/// A square pixel checkbox: yellow with a pixel tick when on, an outline
/// when off. Used by the Sound & feel grid in Settings.
///
/// It flips on the frame of the tap, with no animation and no ripple, and
/// only then reports the change: saving a setting rebuilds the app around
/// it, and that shouldn't hold up the tick.
class PxCheck extends StatefulWidget {
  final bool value;
  final String label; // for screen readers, e.g. "Sound in the app"
  final ValueChanged<bool> onChanged;
  const PxCheck({super.key, required this.value, required this.label, required this.onChanged});

  @override
  State<PxCheck> createState() => _PxCheckState();
}

class _PxCheckState extends State<PxCheck> {
  late bool _on = widget.value;

  @override
  void didUpdateWidget(PxCheck old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _on = widget.value;
  }

  void _toggle() {
    setState(() => _on = !_on);
    final v = _on;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onChanged(v);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      checked: _on,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: _on ? C.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _on ? C.accent : C.line, width: 3),
              ),
              child: _on ? const Center(child: PxIcon('check', size: 14, color: C.onAccent)) : null,
            ),
          ),
        ),
      ),
    );
  }
}
