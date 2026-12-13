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

  /// Creates the players without waiting on them: in browsers, audio
  /// setup can stay pending until the first tap, and boot must not wait.
  void init() {
    if (_pool.isNotEmpty) return;
    for (var k = 0; k < 6; k++) {
      final p = AudioPlayer();
      _pool.add(p);
      _safe(p.setReleaseMode(ReleaseMode.stop));
    }
  }

  void play(String name, {double volume = 0.7}) {
    if (!enabled) return;
    if (_pool.isEmpty) init();
    final p = _pool[_next % _pool.length];
    _next++;
    _safe(p.play(AssetSource('sounds/$name.wav'), volume: volume));
  }

  static Future<void> _safe(Future<void> f) async {
    try {
      await f;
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
