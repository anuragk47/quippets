import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/models.dart';
import '../core/tokens.dart';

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
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            widget.onTap?.call();
            return null;
          }),
        },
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
              boxShadow: enabled ? [BoxShadow(color: C.edge, offset: Offset(0, _down ? 1 : 3))] : null,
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
  const PrimaryButton(this.label, {super.key, this.onTap, this.icon, this.height = 56, this.leading = false});

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Pressable(
      onTap: onTap,
      height: height,
      color: on ? C.accent : C.disabled,
      pressedColor: const Color(0xFFF0BD34),
      padding: EdgeInsets.symmetric(horizontal: leading ? 18 : 16),
      child: Row(mainAxisSize: leading ? MainAxisSize.max : MainAxisSize.min, children: [
        if (icon != null) ...[icon!, const SizedBox(width: 12)],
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
  const SecondaryButton(this.label, {super.key, this.onTap, this.height = 48, this.icon});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        height: height,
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
class PxTabs extends StatelessWidget {
  final List<(String, String)> tabs; // (key, label)
  final String selected;
  final ValueChanged<String> onSelect;
  const PxTabs({super.key, required this.tabs, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.raised, width: 2))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (key, label) in tabs)
            Semantics(
              selected: key == selected,
              button: true,
              child: InkWell(
                onTap: () => onSelect(key),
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
    final p = Paint()..isAntiAlias = false;
    for (final c in pet.cells) {
      p.color = c.color.withAlpha((255 * opacity).round());
      canvas.drawRect(Rect.fromLTWH(ox + c.x * cell, oy + c.y * cell, cell, cell), p);
    }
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
    'close': ['X......X', '.X....X.', '..X..X..', '...XX...', '...XX...', '..X..X..', '.X....X.', 'X......X'],
  };

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _MaskPainter(masks[name] ?? masks['plus']!, color)),
      );
}

class _MaskPainter extends CustomPainter {
  final List<String> mask;
  final Color color;
  _MaskPainter(this.mask, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / mask.length;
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

void toast(BuildContext context, String msg) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(msg, style: px(14, color: C.onBubble)),
    backgroundColor: C.bubble,
    behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 3),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
  ));
}

/// Bottom sheet on phones, centred dialog on wide screens.
Future<T?> showPxSheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) body}) {
  final wide = MediaQuery.of(context).size.width >= 900;
  Widget content(BuildContext ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 28 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!wide)
                Center(child: Container(width: 40, height: 5, margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(3)))),
              Text(title, style: px(24, w: 700, color: C.accent, height: 1.1)),
              const SizedBox(height: 14),
              Flexible(child: SingleChildScrollView(child: body(ctx))),
            ],
          ),
        ),
      );
  if (wide) {
    return showDialog<T>(
      context: context,
      barrierColor: C.scrim,
      builder: (ctx) => Dialog(
        backgroundColor: C.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: C.raised)),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Padding(padding: const EdgeInsets.only(top: 18), child: content(ctx))),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.bg,
    barrierColor: C.scrim,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: content,
  );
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
  const StoreButtons({super.key, this.compact = false, this.stacked = false});

  @override
  Widget build(BuildContext context) {
    Widget b(String store, String sub, String? url) => Pressable(
          onTap: () => openStore(context, url),
          height: compact ? 40 : 52,
          radius: 12,
          color: C.ink,
          pressedColor: const Color(0xFFDCD6EA),
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
          semanticLabel: 'Get it for $store. ${url == null ? 'Coming soon' : ''}',
          child: Row(mainAxisSize: stacked ? MainAxisSize.max : MainAxisSize.min, children: [
            PxIcon('download', size: compact ? 14 : 16, color: C.onBubble),
            SizedBox(width: compact ? 8 : 12),
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!compact) Text(url == null ? 'Coming soon' : sub, style: px(11, color: C.onBubbleMute)),
              Text(store, style: px(compact ? 14 : 16, w: 700, color: C.onBubble)),
            ]),
          ]),
        );
    final a = b('Android', 'Get it on', StoreLinks.android);
    final i = b('iOS', 'Download for', StoreLinks.ios);
    if (stacked) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 10), i]);
    }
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

/// A pixel-art toggle: a stepped-corner track and a square knob that hops
/// across in pixel steps.
class PxSwitch extends StatelessWidget {
  final bool value;
  const PxSwitch({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value ? 1 : 0),
      duration: Duration(milliseconds: reduce ? 0 : 140),
      builder: (context, t, _) => CustomPaint(size: const Size(52, 28), painter: _PxSwitchPainter(t)),
    );
  }
}

class _PxSwitchPainter extends CustomPainter {
  final double t;
  _PxSwitchPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    const u = 4.0; // 13 x 7 cells
    final p = Paint()..isAntiAlias = false;
    void cell(double x, double y, double w, double h, Color c) {
      p.color = c;
      canvas.drawRect(Rect.fromLTWH(x * u, y * u, w * u, h * u), p);
    }

    final on = Color.lerp(C.line, C.accent, t)!;
    final edge = Color.lerp(const Color(0xFF231C44), const Color(0xFFB8892A), t)!;
    // Track with stepped corners and a darker pixel outline.
    cell(1, 0, 11, 1, edge);
    cell(1, 6, 11, 1, edge);
    cell(0, 1, 1, 5, edge);
    cell(12, 1, 1, 5, edge);
    cell(1, 1, 11, 5, on);
    // Knob: 5x5 with stepped corners, moving in whole cells.
    final kx = 1 + (t * 6).round().toDouble();
    cell(kx + 1, 1, 3, 5, C.ink);
    cell(kx, 2, 5, 3, C.ink);
    cell(kx + 1, 5, 3, 1, const Color(0xFFBDB4DC)); // shade
    cell(kx + 1, 2, 1, 1, const Color(0xFFFFFFFF)); // shine
  }

  @override
  bool shouldRepaint(covariant _PxSwitchPainter old) => old.t != t;
}
