import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Short sound effects from assets/sounds. A small pool of players lets
/// sounds overlap when someone taps fast. Browsers only allow audio after
/// the first tap, which is always a boop here, so no special handling.
class Sfx {
  Sfx._();
  static final Sfx i = Sfx._();

  final List<AudioPlayer> _pool = [];
  int _next = 0;
  bool enabled = true;
  bool haptics = true;

  Future<void> init() async {
    for (var k = 0; k < 6; k++) {
      final p = AudioPlayer();
      try {
        await p.setReleaseMode(ReleaseMode.stop);
      } catch (_) {}
      _pool.add(p);
    }
  }

  void play(String name, {double volume = 0.7}) {
    if (!enabled || _pool.isEmpty) return;
    final p = _pool[_next % _pool.length];
    _next++;
    _go(p, name, volume);
  }

  Future<void> _go(AudioPlayer p, String name, double v) async {
    try {
      await p.stop();
      await p.play(AssetSource('sounds/$name.wav'), volume: v);
    } catch (_) {
      // A missing or blocked sound should never break a boop.
    }
  }

  void tick() {
    if (haptics) HapticFeedback.selectionClick();
  }

  void thump() {
    if (haptics) HapticFeedback.lightImpact();
  }
}
