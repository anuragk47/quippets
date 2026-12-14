import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Web sounds through the Web Audio API. Each sound is fetched and decoded
/// once, then every boop just starts a tiny buffer player: no audio element,
/// no re-decoding on the main thread mid-animation, and no start-up delay.
class WebSfx {
  static bool get supported => true;

  static web.AudioContext? _ctx;
  static final Map<String, web.AudioBuffer> _buffers = {};
  static final Map<String, Future<web.AudioBuffer?>> _loading = {};

  static web.AudioContext _context() {
    final c = _ctx ??= web.AudioContext();
    // Phones start the context suspended until a tap; play() is called from one.
    if (c.state == 'suspended') unawaited(c.resume().toDart.then((_) {}, onError: (_) {}));
    return c;
  }

  static Future<web.AudioBuffer?> _load(String name) {
    return _loading.putIfAbsent(name, () async {
      try {
        final res = await web.window.fetch('assets/assets/sounds/$name.wav'.toJS).toDart;
        final bytes = await res.arrayBuffer().toDart;
        final buf = await _context().decodeAudioData(bytes).toDart;
        _buffers[name] = buf;
        return buf;
      } catch (_) {
        _loading.remove(name); // try again next time
        return null;
      }
    });
  }

  /// Decode sounds ahead of time (after the first tap).
  static void preload(Iterable<String> names) {
    for (final n in names) {
      unawaited(_load(n));
    }
  }

  static void play(String name, double volume) {
    try {
      final ctx = _context();
      final buf = _buffers[name];
      if (buf == null) {
        // First time: decode, then play (a one-off delay for this sound only).
        unawaited(_load(name).then((b) {
          if (b != null) _start(ctx, b, volume);
        }));
        return;
      }
      _start(ctx, buf, volume);
    } catch (_) {
      // Sound must never break a boop.
    }
  }

  static void _start(web.AudioContext ctx, web.AudioBuffer buf, double volume) {
    final src = ctx.createBufferSource()..buffer = buf;
    final gain = ctx.createGain();
    gain.gain.value = volume;
    src.connect(gain);
    gain.connect(ctx.destination);
    src.start();
  }
}
