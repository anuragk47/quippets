import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/painting.dart';

/// Pixel art drawn as hundreds of little squares costs the browser a draw
/// call per square on every frame. On the web we draw still things once into
/// an image at screen resolution and then blit that image each frame.
/// (Android draws pictures fast already, so it keeps them.)
const bool rasterStills = kIsWeb;

double get screenDpr {
  final views = ui.PlatformDispatcher.instance.views;
  return views.isEmpty ? 1.0 : views.first.devicePixelRatio;
}

/// A still drawing kept as a picture (native) or an image (web).
class Still {
  static int _logged = 0;
  Still._(this._pic, this._img, this._size);
  final ui.Picture? _pic;
  final ui.Image? _img;
  final Size _size;
  static final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  /// Records [draw] into a [size] logical-pixel area starting at the origin.
  factory Still.record(Size size, void Function(Canvas c) draw, {bool raster = rasterStills}) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    if (!raster) {
      draw(c);
      return Still._(rec.endRecording(), null, size);
    }
    final dpr = screenDpr;
    if (_logged++ < 300 && Uri.base.queryParameters.containsKey('pplog')) {
      // ignore: avoid_print
      print('[pp] still ${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)} @$dpr #$_logged');
    }
    final w = (size.width * dpr).ceil().clamp(1, 8192);
    final h = (size.height * dpr).ceil().clamp(1, 8192);
    c.scale(dpr);
    draw(c);
    final pic = rec.endRecording();
    final img = pic.toImageSync(w, h);
    pic.dispose();
    return Still._(null, img, Size(w / dpr, h / dpr));
  }

  void draw(Canvas c) {
    final pic = _pic;
    if (pic != null) {
      c.drawPicture(pic);
      return;
    }
    final img = _img!;
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Offset.zero & _size, _paint);
  }

  void dispose() {
    _pic?.dispose();
    _img?.dispose();
  }
}
