import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../core/tokens.dart';

/// A small frame meter for comparing smoothness on a real phone.
/// Turn it on with `?hud=1`. It shows, for the frames actually drawn:
///   fps     frames per second over the last 2 s
///   worst   the longest gap between two frames in the last 2 s
///   hitch   how many frames came late since the last reset (tap to reset).
/// A frame is late when it took 1.5× longer than the screen's usual pace,
/// so 60 fps and 120 fps are judged fairly against themselves. Gaps longer
/// than 250 ms are the app resting on purpose and aren't counted.
class FrameHud extends StatefulWidget {
  const FrameHud({super.key});

  static bool get enabled => Uri.base.queryParameters['hud'] == '1';

  @override
  State<FrameHud> createState() => _FrameHudState();
}

class _FrameHudState extends State<FrameHud> {
  final List<double> _gaps = []; // ms, recent
  final List<double> _at = []; // ms timestamps of those gaps
  double? _last;
  int _frames = 0, _late = 0;
  Timer? _timer;
  bool _alive = true;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPersistentFrameCallback(_onFrame);
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _alive = false; // persistent callbacks can't be removed
    _timer?.cancel();
    super.dispose();
  }

  void _onFrame(Duration ts) {
    if (!_alive) return;
    final now = ts.inMicroseconds / 1000.0;
    final last = _last;
    _last = now;
    if (last == null) return;
    final gap = now - last;
    if (gap <= 0 || gap > 250) return;
    _gaps.add(gap);
    _at.add(now);
    while (_at.isNotEmpty && now - _at.first > 2000) {
      _at.removeAt(0);
      _gaps.removeAt(0);
    }
    _frames++;
    if (gap > _pace * 1.5) _late++;
  }

  /// The screen's usual frame gap: a low percentile of recent gaps.
  double get _pace {
    if (_gaps.length < 10) return 16.7;
    final s = [..._gaps]..sort();
    return max(6.0, s[(s.length * .2).floor()]);
  }

  @override
  Widget build(BuildContext context) {
    final n = _gaps.length;
    final span = n < 2 ? 0.0 : _at.last - _at.first + _gaps.first;
    final fps = span > 0 ? n * 1000 / span : 0.0;
    final worst = n == 0 ? 0.0 : _gaps.reduce(max);
    final pct = _frames == 0 ? 0.0 : _late * 100 / _frames;
    final style = px(12, color: C.ink, height: 1.3);
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 96),
          child: Material(
           type: MaterialType.transparency,
           child: GestureDetector(
            onTap: () => setState(() {
              _frames = 0;
              _late = 0;
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(6)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('fps ${fps.round()}  worst ${worst.round()}ms', style: style),
                Text('hitch $_late/$_frames (${pct.toStringAsFixed(1)}%)', style: style.copyWith(color: pct > 5 ? const Color(0xFFFF8A7A) : const Color(0xFF8BE38F))),
                Text('tap to reset', style: px(10, color: C.mute, height: 1.3)),
              ]),
            ),
          ),
         ),
        ),
      ),
    );
  }
}
