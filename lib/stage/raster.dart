import 'dart:typed_data';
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

/// Collects solid squares and draws them in one go. On the web every
/// drawRect is a separate trip from Dart into CanvasKit; a boop with its
/// particles, motes and scene bits was hundreds of trips per frame. Here they
/// become one drawVertices call. On Android it just draws each square
/// straight away (already fast there).
class RectBatch {
  RectBatch(this.canvas);
  final Canvas canvas;
  static final Paint _direct = Paint()..isAntiAlias = false;
  static final Paint _vpaint = Paint()..isAntiAlias = false;
  static Float32List _pos = Float32List(6 * 2 * 512);
  static Int32List _col = Int32List(6 * 512);
  int _n = 0; // squares queued

  /// Off by default: on the benchmark (no graphics chip) it made no
  /// difference. `?batch=1` turns it on, to compare on a real phone.
  static final bool _on = kIsWeb && Uri.base.queryParameters['batch'] == '1';

  void add(Rect r, Color c) {
    if (!_on) {
      _direct.color = c;
      canvas.drawRect(r, _direct);
      return;
    }
    if (c.a == 0) return;
    if ((_n + 1) * 6 > _col.length) _grow();
    final l = r.left, t = r.top, rt = r.right, b = r.bottom;
    var i = _n * 12;
    final pos = _pos;
    pos[i++] = l; pos[i++] = t; pos[i++] = rt; pos[i++] = t; pos[i++] = rt; pos[i++] = b;
    pos[i++] = l; pos[i++] = t; pos[i++] = rt; pos[i++] = b; pos[i++] = l; pos[i++] = b;
    final argb = c.toARGB32().toSigned(32);
    final j = _n * 6;
    for (var k = 0; k < 6; k++) {
      _col[j + k] = argb;
    }
    _n++;
  }

  void _grow() {
    final pos = Float32List(_pos.length * 2)..setAll(0, _pos);
    final col = Int32List(_col.length * 2)..setAll(0, _col);
    _pos = pos;
    _col = col;
  }

  /// Draws what's queued. Call before drawing anything else on top, and at the end.
  void flush() {
    if (_n == 0) return;
    final v = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_pos, 0, _n * 12),
      colors: Int32List.sublistView(_col, 0, _n * 6),
    );
    canvas.drawVertices(v, BlendMode.dst, _vpaint);
    v.dispose();
    _n = 0;
  }
}
