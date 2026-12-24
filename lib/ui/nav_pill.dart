import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';
import 'kit.dart';

/// One thing in the navigation. Without an [id] it's a button rather than a
/// page, so the highlight never rests on it.
class NavItem {
  final String? id;
  final String label;
  final Widget Function(bool selected) icon;
  final VoidCallback onTap;

  /// Space before the icon when names show.
  final double labelLeft;
  const NavItem({required this.id, required this.label, required this.icon, required this.onTap, this.labelLeft = 16});
}

/// The navigation: your pets, All pets and Settings in one floating pill.
/// Icons only on phones, with names on iPad and desktop.
///
/// The page you're on has a yellow outline that glides between icons,
/// stretching on the way. Drag along the pill and it follows your finger;
/// let go to open the page it's on.
class NavPill extends StatefulWidget {
  final List<NavItem> items;
  final String selected;
  final bool vertical;
  final bool labels;
  final double maxExtent;
  const NavPill({super.key, required this.items, required this.selected, required this.vertical, required this.labels, required this.maxExtent});

  @override
  State<NavPill> createState() => NavPillState();
}

/// An edge of the highlight on a critically damped spring: it can be sent
/// somewhere else at any time without a jump, and never overshoots.
class _Edge {
  double x = 0, v = 0;

  void step(double to, double stiffness, double dt) {
    final d = x - to;
    final t = (v + stiffness * d) * dt;
    final e = exp(-stiffness * dt);
    x = to + (d + t) * e;
    v = (v - stiffness * t) * e;
  }
}

class NavPillState extends State<NavPill> with SingleTickerProviderStateMixin {
  // The edge in front hurries and the one behind catches up: that's the
  // stretch. Under a finger both keep close.
  static const _front = 27.0, _back = 17.0, _held = 38.0;

  late final Ticker _ticker = createTicker(_tick);
  final GlobalKey _area = GlobalKey();
  final Map<String, GlobalKey> _keys = {};
  final ValueNotifier<int> _repaint = ValueNotifier(0);
  final _Edge _a = _Edge(), _b = _Edge(); // start and end, along the pill
  Rect? _at; // where the highlight is while it moves; null = resting on its item
  Duration _last = Duration.zero;

  double? _finger; // along the pill, while dragging
  String? _over; // the item under the finger
  String? _sent; // let go on this one; its page is opening

  String get _target => _over ?? _sent ?? widget.selected;

  GlobalKey _keyOf(String id) => _keys[id] ??= GlobalKey();

  double _start(Rect r) => widget.vertical ? r.top : r.left;
  double _end(Rect r) => widget.vertical ? r.bottom : r.right;

  /// Where an item is, inside the pill.
  Rect? _rectOf(String id) {
    final box = _keys[id]?.currentContext?.findRenderObject();
    final area = _area.currentContext?.findRenderObject();
    if (box is! RenderBox || area is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: area) & box.size;
  }

  /// The highlight, for the painter and tests.
  Rect? get highlight => _at ?? _rectOf(_target);

  @override
  void didUpdateWidget(NavPill old) {
    super.didUpdateWidget(old);
    _sent = null;
    if (old.vertical != widget.vertical || old.labels != widget.labels) {
      _rest();
    } else if (old.selected != widget.selected && _finger == null) {
      _go(_rectOf(old.selected));
    }
    _keys.removeWhere((id, _) => !widget.items.any((i) => i.id == id));
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _rest() {
    _ticker.stop();
    _at = null;
    _repaint.value++;
  }

  /// Sets off from where the highlight is now ([from] if it was resting).
  void _go(Rect? from) {
    if (MediaQuery.of(context).disableAnimations || (_at ?? from) == null) return _rest();
    if (_at == null) {
      _at = from;
      _a
        ..x = _start(from!)
        ..v = 0;
      _b
        ..x = _end(from)
        ..v = 0;
    }
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration t) {
    // After a slow frame carry on from where it was instead of jumping ahead.
    final dt = min((t - _last).inMicroseconds / 1e6, 1 / 40);
    _last = t;
    final to = _rectOf(_target);
    final at = _at;
    if (to == null || at == null) return _rest();
    var a = _start(to), b = _end(to);
    final finger = _finger;
    if (finger != null) {
      // Centred on the finger, but never past the first or last page.
      final half = (b - a) / 2;
      final ends = [for (final i in widget.items) if (i.id != null) _rectOf(i.id!)].whereType<Rect>();
      final c = finger.clamp(ends.map(_start).reduce(min) + half, max(ends.map(_start).reduce(min) + half, ends.map(_end).reduce(max) - half));
      a = c - half;
      b = c + half;
      _a.step(a, _held, dt);
      _b.step(b, _held, dt);
    } else {
      final forward = a + b > _a.x + _b.x;
      _a.step(a, forward ? _back : _front, dt);
      _b.step(b, forward ? _front : _back, dt);
      if ((_a.x - a).abs() < .3 && (_b.x - b).abs() < .3 && _a.v.abs() < 8 && _b.v.abs() < 8) return _rest();
    }
    final e = max(_b.x, _a.x + 8);
    _at = widget.vertical ? Rect.fromLTRB(to.left, _a.x, to.right, e) : Rect.fromLTRB(_a.x, to.top, e, to.bottom);
    _repaint.value++;
  }

  // ---------- dragging along the pill ----------

  /// The page item nearest [x].
  String _nearest(double x) {
    var best = _target;
    var gap = double.infinity;
    for (final i in widget.items) {
      final r = i.id == null ? null : _rectOf(i.id!);
      if (r == null) continue;
      final d = x < _start(r) ? _start(r) - x : max(0.0, x - _end(r));
      if (d < gap) {
        gap = d;
        best = i.id!;
      }
    }
    return best;
  }

  void _dragTo(Offset p) {
    final from = _rectOf(_target);
    final x = widget.vertical ? p.dy : p.dx;
    _finger = x;
    final over = _nearest(x);
    if (over != _over) setState(() => _over = over);
    _go(from);
  }

  void _dragEnd({bool open = true}) {
    final over = _over;
    if (_finger == null) return;
    _finger = null;
    final go = open && over != null && over != widget.selected;
    setState(() {
      _over = null;
      _sent = go ? over : null;
    });
    if (go) widget.items.firstWhere((i) => i.id == over).onTap();
  }

  @override
  Widget build(BuildContext context) {
    final vertical = widget.vertical, labels = widget.labels;
    final gap = vertical || labels ? 4.0 : 0.0;
    final cells = <Widget>[
      for (final (n, i) in widget.items.indexed) ...[
        if (n > 0 && gap > 0) SizedBox(width: vertical ? 0 : gap, height: vertical ? gap : 0),
        if (i.id == null)
          Padding(
            padding: vertical ? const EdgeInsets.symmetric(vertical: 5) : const EdgeInsets.symmetric(horizontal: 6),
            child: CustomPaint(painter: const _DashedPill(), child: _Cell(item: i, selected: false, vertical: vertical, labelled: false)),
          )
        else
          KeyedSubtree(key: _keyOf(i.id!), child: _Cell(item: i, selected: i.id == _target, vertical: vertical, labelled: labels)),
      ],
    ];
    void start(DragStartDetails d) => _dragTo(d.localPosition);
    void update(DragUpdateDetails d) => _dragTo(d.localPosition);
    void end(DragEndDetails _) => _dragEnd();
    void cancel() => _dragEnd(open: false);
    return ConstrainedBox(
      constraints: vertical ? BoxConstraints(maxHeight: max(0, widget.maxExtent)) : BoxConstraints(maxWidth: max(0, widget.maxExtent)),
      // Very narrow windows and very long names: the whole pill shrinks.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: MediaQuery.withNoTextScaling(
          child: GestureDetector(
            onHorizontalDragStart: vertical ? null : start,
            onHorizontalDragUpdate: vertical ? null : update,
            onHorizontalDragEnd: vertical ? null : end,
            onHorizontalDragCancel: vertical ? null : cancel,
            onVerticalDragStart: vertical ? start : null,
            onVerticalDragUpdate: vertical ? update : null,
            onVerticalDragEnd: vertical ? end : null,
            onVerticalDragCancel: vertical ? cancel : null,
            child: CustomPaint(
              key: _area,
              painter: _HighlightPainter(this, floating(vertical ? 35 : 999)),
              // The icons keep their own layer, so only the highlight is
              // redrawn while it moves.
              child: RepaintBoundary(
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(
                    padding: EdgeInsets.all(labels ? 8 : 6),
                    child: Flex(direction: vertical ? Axis.vertical : Axis.horizontal, mainAxisSize: MainAxisSize.min, children: cells),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The pill itself and the highlight inside it.
class _HighlightPainter extends CustomPainter {
  final NavPillState s;
  final BoxDecoration pill;
  _HighlightPainter(this.s, this.pill) : super(repaint: s._repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final box = pill.createBoxPainter(() {});
    box.paint(canvas, Offset.zero, ImageConfiguration(size: size));
    box.dispose();
    final r = s.highlight;
    if (r == null) return;
    RRect round(Rect r) => RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide / 2));
    canvas.drawRRect(round(r), Paint()..color = C.raised);
    canvas.drawRRect(
      round(r.deflate(1)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = C.accent,
    );
  }

  // Items may have moved (a new pet, a longer name).
  @override
  bool shouldRepaint(_HighlightPainter old) => true;
}

class _Cell extends StatelessWidget {
  final NavItem item;
  final bool selected;
  final bool vertical;
  final bool labelled;
  const _Cell({required this.item, required this.selected, required this.vertical, required this.labelled});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        label: item.label,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: item.onTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: labelled ? null : (vertical ? 56 : 64),
              height: labelled ? 56 : (vertical ? 46 : 48),
              padding: labelled ? EdgeInsets.only(left: item.labelLeft, right: 18) : null,
              alignment: labelled ? null : Alignment.center,
              child: labelled
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      item.icon(selected),
                      const SizedBox(width: 8),
                      Text(item.label, style: px(15, w: 600, color: selected ? C.ink : C.mute)),
                    ])
                  : item.icon(selected),
            ),
          ),
        ),
      );
}

/// The empty spot's dashed outline.
class _DashedPill extends CustomPainter {
  const _DashedPill();

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(1);
    final path = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide / 2)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF7A6FA8);
    for (final m in path.computeMetrics()) {
      final n = (m.length / 9).round();
      final step = m.length / n;
      for (var i = 0; i < n; i++) {
        canvas.drawPath(m.extractPath(i * step, i * step + step * .55), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPill old) => false;
}
