import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import 'sfx_stub.dart' if (dart.library.js_interop) 'sfx_web.dart';

/// Short sound effects from assets/sounds. A small pool of players lets
/// sounds overlap when someone taps fast. Browsers only allow audio after
/// the first tap, which is always a boop here, so no special handling.
///
/// Sounds respect the phone: they play at the media volume and never pause
/// your music; iOS mutes them with the silent switch; Android mutes them on
/// Vibrate, Silent and Do Not Disturb ([phoneSound], kept up to date by
/// WidgetBridge.phoneQuiet).
class Sfx {
  Sfx._();
  static final Sfx i = Sfx._();

  final List<AudioPlayer> _pool = [];
  int _next = 0;
  bool enabled = true;
  bool haptics = true;

  /// False while the phone wants quiet (Android ringer mode, Do Not Disturb).
  bool phoneSound = true;

  /// False on Silent or with the phone's touch feedback off.
  bool phoneHaptics = true;

  /// Short game sounds that mix with whatever else is playing. iOS: the
  /// ambient category follows the silent switch.
  static final _context = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  /// Creates the players without waiting on them: in browsers, audio
  /// setup can stay pending until the first tap, and boot must not wait.
  void init() {
    if (WebSfx.supported) return; // the web uses Web Audio (sfx_web.dart)
    if (_pool.isNotEmpty) return;
    for (var k = 0; k < 6; k++) {
      final p = AudioPlayer();
      _pool.add(p);
      _safe(p.setAudioContext(_context));
      _safe(p.setReleaseMode(ReleaseMode.stop));
    }
  }

  bool _preloaded = false;

  /// Sounds to decode ahead of time on the web (after the first tap).
  Iterable<String> Function()? warmUp;

  void play(String name, {double volume = 0.7}) {
    if (!enabled || !phoneSound) return;
    if (WebSfx.supported) {
      WebSfx.play(name, volume);
      if (!_preloaded) {
        _preloaded = true;
        WebSfx.preload([...?warmUp?.call(), 'combo', 'purr', 'boom', 'whoosh', 'thud', 'yawn']);
      }
      return;
    }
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
    if (haptics && phoneHaptics) HapticFeedback.selectionClick();
  }

  void thump() {
    if (haptics && phoneHaptics) HapticFeedback.lightImpact();
  }
}
