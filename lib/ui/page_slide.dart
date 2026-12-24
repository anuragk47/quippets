import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// How a page gives way to the next one.
enum PageMove {
  /// Phones: the two pages sit side by side and slide.
  slide,

  /// Bigger screens and phones on their side: the old page fades off.
  fade,
}

/// Moves between the navigation's pages.
///
/// Made to stay smooth: the page you leave is a still picture (taken in
/// [capture], just before the switch), the page you go to is built and drawn
/// before anything moves, and its pet waits until it has arrived before it
/// starts playing. Between moves there's nothing extra to do.
///
/// The web can't take that picture quickly, and redraws the whole page every
/// frame. There the new page only settles in over the last few pixels, and
/// big windows switch at once.
class PageSlide extends StatefulWidget {
  final Widget child;
  const PageSlide({super.key, required this.child});

  @override
  State<PageSlide> createState() => PageSlideState();
}

class PageSlideState extends State<PageSlide> with SingleTickerProviderStateMixin {
  static const slideTime = Duration(milliseconds: 320);
  static const fadeTime = Duration(milliseconds: 180);
  static const webTime = Duration(milliseconds: 220);
  static const webNudge = 28.0;

  final GlobalKey _shot = GlobalKey();
  late final AnimationController _c = AnimationController(vsync: this)..addStatusListener(_status);
  late final Animation<double> _fade = ReverseAnimation(_c);
  ui.Image? _old;
  PageMove _how = PageMove.slide;
  int _dir = 1;
  bool _moving = false;
  int _turn = 0;

  bool get moving => _moving;

  void _status(AnimationStatus s) {
    if (s == AnimationStatus.completed) _finish();
  }

  void _finish() {
    if (!mounted) return;
    setState(() {
      _moving = false;
      _drop();
    });
  }

  void _drop() {
    final old = _old;
    _old = null;
    old?.dispose();
  }

  @override
  void dispose() {
    _c.dispose();
    _drop();
    super.dispose();
  }

  /// Call right before switching to another page. [dir]: 1 when the new page
  /// is further along the navigation, -1 when it's before this one. Works
  /// mid-move too: what's on screen then is what slides away.
  void capture(PageMove how, int dir) {
    if (MediaQuery.of(context).disableAnimations || (kIsWeb && how == PageMove.fade)) return;
    ui.Image? img;
    if (!kIsWeb) {
      try {
        final box = _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        img = box.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
      } catch (_) {
        return; // no picture: switch at once, as before
      }
    }
    _c.stop();
    setState(() {
      _drop();
      _old = img;
      _how = how;
      _dir = dir;
      _moving = true;
      _c.value = 0;
    });
    // Building and first drawing a page can take longer than a frame. Get
    // that over with while it's out of sight, then move.
    final turn = ++_turn;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || turn != _turn) return;
        final slide = _how == PageMove.slide;
        _c.animateTo(1, duration: kIsWeb ? webTime : (slide ? slideTime : fadeTime), curve: slide ? Curves.easeOutCubic : Curves.easeOut);
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (context, box) {
      final w = kIsWeb ? webNudge : box.maxWidth;
      final old = _old;
      final slide = _moving && _how == PageMove.slide;
      return RepaintBoundary(
        key: _shot,
        child: AnimatedBuilder(
          animation: _c,
          // Its own layer, so sliding moves it instead of redrawing it.
          child: RepaintBoundary(child: TickerMode(enabled: !_moving, child: widget.child)),
          builder: (context, page) {
            // Whole screen pixels, so pixel art doesn't shimmer on the way.
            final dx = slide ? (w * _c.value * dpr).roundToDouble() / dpr : 0.0;
            return Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
              Transform.translate(offset: Offset(slide ? _dir * (w - dx) : 0, 0), child: page),
              if (old != null)
                IgnorePointer(
                  child: slide
                      ? Transform.translate(offset: Offset(-_dir * dx, 0), child: RawImage(image: old, fit: BoxFit.fill, filterQuality: FilterQuality.none))
                      : RawImage(image: old, fit: BoxFit.fill, filterQuality: FilterQuality.none, opacity: _fade),
                ),
            ]);
          },
        ),
      );
    });
  }
}
