import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'particles.dart' show shapes;
import 'raster.dart';

/// Habitat backdrops for the pet stage (and the widget preview).
///
/// Everything is drawn on a coarse pixel grid ([u]) in muted colours so the
/// pet always stays the brightest thing on screen. Scenes follow the local
/// clock (day, dusk, night) and react to boops, combos and landings.
///
/// For testing, add ?time=day, ?time=dusk or ?time=night to the URL.

/// 0 = night, 1 = full day, with smooth dawn (5-7h) and dusk (17:30-19:30).
double sceneDaylight([DateTime? at]) {
  final q = Uri.base.queryParameters['time'];
  if (q == 'day') return 1;
  if (q == 'night') return 0;
  if (q == 'dusk') return .5;
  final t = at ?? DateTime.now();
  final h = t.hour + t.minute / 60;
  double ss(double a, double b, double x) {
    final v = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return v * v * (3 - 2 * v);
  }

  return ss(5, 7, h) * (1 - ss(17.5, 19.5, h));
}

class _Pal {
  final Color top, bottom, floor, edge, far;
  const _Pal(this.top, this.bottom, this.floor, this.edge, this.far);
  _Pal lerp(_Pal b, double t) => _Pal(
        Color.lerp(top, b.top, t)!,
        Color.lerp(bottom, b.bottom, t)!,
        Color.lerp(floor, b.floor, t)!,
        Color.lerp(edge, b.edge, t)!,
        Color.lerp(far, b.far, t)!,
      );
}

const _night = <String, _Pal>{
  'land': _Pal(Color(0xFF141130), Color(0xFF262552), Color(0xFF1D3A29), Color(0xFF2A5236), Color(0xFF1A2A2C)),
  'sea': _Pal(Color(0xFF14305A), Color(0xFF0C1C3A), Color(0xFF34312A), Color(0xFF4A4535), Color(0xFF163C48)),
  'sky': _Pal(Color(0xFF16143A), Color(0xFF2E2A62), Color(0xFF4E4A80), Color(0xFF6A6698), Color(0xFF3A3870)),
  'space': _Pal(Color(0xFF0B0819), Color(0xFF1C1235), Color(0xFF3A3456), Color(0xFF4F4870), Color(0xFF2A2442)),
  'snow': _Pal(Color(0xFF121734), Color(0xFF252D58), Color(0xFF5C6890), Color(0xFF7884AC), Color(0xFF18283A)),
};

const _day = <String, _Pal>{
  'land': _Pal(Color(0xFF3A4A8C), Color(0xFF6378B0), Color(0xFF2F5B3D), Color(0xFF467F50), Color(0xFF35574F)),
  'sea': _Pal(Color(0xFF2F6CA0), Color(0xFF1C4677), Color(0xFF6B6248), Color(0xFF8A7E5A), Color(0xFF245E6E)),
  'sky': _Pal(Color(0xFF3E58A8), Color(0xFF7F86CC), Color(0xFFA9A6D8), Color(0xFFC4C1EA), Color(0xFF9EA4DA)),
  'space': _Pal(Color(0xFF150F2C), Color(0xFF2A1A4A), Color(0xFF4F4870), Color(0xFF6A6290), Color(0xFF3A3358)),
  'snow': _Pal(Color(0xFF41538E), Color(0xFF7183B8), Color(0xFFA8B6D6), Color(0xFFC8D4EC), Color(0xFF2E4A5E)),
};

const _dusk = Color(0xFFE08A6A);

/// Fixed, seeded placement of scenery for one habitat (fractions of size).
class _Layout {
  final List<List<double>> stars = []; // fx, fy, phase, big
  final List<List<double>> tufts = []; // fx, blades, height
  final List<List<double>> flowers = []; // fx, height, colourIndex
  final List<List<double>> weeds = []; // fx, height, phase
  final List<List<double>> specks = []; // fx, fy(0..1 of floor), shade
  final List<List<double>> trees = []; // fx, height
  final List<List<double>> craters = []; // fx, fy, w
  final List<List<double>> bumps = []; // fx, r
  final List<List<double>> clouds = []; // fy, speed, offset, shape, depth
  final double seedA, seedB;

  _Layout(String hab)
      : seedA = Random(hab.hashCode).nextDouble() * 6,
        seedB = Random(hab.hashCode + 7).nextDouble() * 6 {
    final r = Random(hab.hashCode ^ 0x5ca1e);
    double rr(double a, double b) => a + r.nextDouble() * (b - a);
    for (var i = 0; i < 46; i++) {
      stars.add([r.nextDouble(), rr(.03, .62), r.nextDouble(), r.nextDouble() < .15 ? 1 : 0]);
    }
    for (var i = 0; i < 9; i++) {
      tufts.add([(i + rr(.1, .9)) / 9, rr(2, 4).roundToDouble(), rr(2, 4).roundToDouble()]);
    }
    for (var i = 0; i < 4; i++) {
      flowers.add([rr(.05, .95), rr(3, 5).roundToDouble(), i % 3 + 0.0]);
    }
    final wx = [.09, .23, .78, .92];
    for (var i = 0; i < wx.length; i++) {
      weeds.add([wx[i] + rr(-.03, .03), rr(9, 16).roundToDouble(), r.nextDouble() * 6]);
    }
    for (var i = 0; i < 26; i++) {
      specks.add([r.nextDouble(), rr(.15, .95), r.nextDouble()]);
    }
    trees.addAll([
      [rr(.06, .12), rr(15, 19).roundToDouble()],
      [rr(.2, .26), rr(10, 13).roundToDouble()],
      [rr(.84, .92), rr(16, 21).roundToDouble()],
    ]);
    for (var i = 0; i < 5; i++) {
      craters.add([(i + rr(.15, .85)) / 5, rr(.25, .8), rr(4, 8).roundToDouble()]);
    }
    var x = -.02;
    while (x < 1.05) {
      final rad = rr(3, 6).roundToDouble();
      bumps.add([x, rad]);
      x += rr(.07, .12);
    }
    for (var i = 0; i < 4; i++) {
      clouds.add([rr(.08, .45), rr(.004, .012), r.nextDouble(), i % 2 + 0.0, i < 2 ? 0 : 1]);
    }
  }
}

class _Mote {
  final String kind;
  double x, y, vx, vy, age = 0, life, size;
  final Color color;
  final double phase;
  _Mote(this.kind, this.x, this.y, {this.vx = 0, this.vy = 0, required this.life, required this.color, this.size = 1, this.phase = 0});
}

class _Shoot {
  double x, y;
  final double vx, vy, t0, dur;
  _Shoot(this.x, this.y, this.vx, this.vy, this.t0, this.dur);
}

/// Live state of a scene: sway, ambient motes and reactions.
class SceneFx {
  final _rng = Random();
  String _hab = '';
  _Layout? _lay;
  Size _size = Size.zero;
  double _floorTop = 0;
  double _u = 3;
  double _now = 0;

  double rustle = 0;
  double _rustleX = .5; // fraction of width
  double _rustleDir = 1;
  double _cloudKick = 0;
  double _rainbowT0 = -1e9;
  double _auroraT0 = -1e9;
  double _nextAmbient = 0;
  double _nextShoot = 3000;
  final List<_Mote> _motes = [];
  final List<_Shoot> _shoots = [];

  double _rr(double a, double b) => a + _rng.nextDouble() * (b - a);

  /// How lively the scene is right now: 2 = reacting (needs every frame),
  /// 1 = gentle ambient motion (falling snow, rising bubbles), 0 = still.
  int get activity {
    if (rustle > 0 || _cloudKick > 0 || _shoots.isNotEmpty || _now - _rainbowT0 < 2800 || _now - _auroraT0 < 4000) return 2;
    for (final m in _motes) {
      if (m.kind != 'flake' && m.kind != 'bubble') return 2;
    }
    return _motes.isEmpty ? 0 : 1;
  }

  void reset() {
    _motes.clear();
    _shoots.clear();
    rustle = 0;
    _cloudKick = 0;
    _rainbowT0 = -1e9;
    _auroraT0 = -1e9;
  }

  _Layout _layout(String hab) {
    if (hab != _hab || _lay == null) {
      _hab = hab;
      _lay = _Layout(hab);
      reset();
    }
    return _lay!;
  }

  static double unitFor(Size s) => max(2.0, (s.height / 90).floorToDouble());

  /// Advance by [dt] ms. [now] is the stage clock in ms.
  void step(double dt, double now, Size size, String hab, double floorFrac, bool reduce, double daylight) {
    _layout(hab);
    _size = size;
    _u = unitFor(size);
    _floorTop = (size.height * floorFrac / _u).round() * _u;
    _now = now;
    final k = dt / 16.7;
    rustle = max(0, rustle - dt / 1100);
    _cloudKick = max(0, _cloudKick - dt / 1500);
    if (reduce || size == Size.zero) {
      _motes.clear();
      _shoots.clear();
      return;
    }
    final u = _u;
    final w = size.width;

    // Ambient life.
    if (now > _nextAmbient) {
      switch (hab) {
        case 'sea':
          final weed = _lay!.weeds[_rng.nextInt(_lay!.weeds.length)];
          _bubble(weed[0] * w, _floorTop - u);
          _nextAmbient = now + _rr(700, 1600);
          break;
        case 'snow':
          _motes.add(_Mote('flake', _rr(0, w), -u, vx: _rr(-.1, .1) * u, vy: _rr(.12, .3) * u, life: 12000, color: const Color(0xCCFFFFFF), size: _rng.nextDouble() < .2 ? 2 : 1, phase: _rr(0, 6)));
          _nextAmbient = now + _rr(140, 320);
          break;
        case 'land':
          if (daylight > .4 && _rng.nextDouble() < .25) _petal(_rr(.1, .9) * w, _floorTop, gentle: true);
          _nextAmbient = now + _rr(2500, 5000);
          break;
        default:
          _nextAmbient = now + 2000;
      }
    }
    final starry = hab == 'space' || daylight < .5;
    if (starry && hab != 'sea' && now > _nextShoot) {
      _shoot();
      _nextShoot = now + _rr(hab == 'space' ? 5000 : 9000, hab == 'space' ? 11000 : 18000);
    }

    for (final m in _motes) {
      m.age += dt;
      switch (m.kind) {
        case 'bubble':
          m.y += m.vy * k;
          m.x += sin(m.age / 260 + m.phase) * .25 * u * k;
          if (m.y < size.height * .06) m.age = m.life;
          break;
        case 'flake':
          m.y += m.vy * k;
          m.x += (m.vx + sin(m.age / 700 + m.phase) * .12 * u) * k;
          if (m.y > _floorTop + (m.phase / 6) * (size.height - _floorTop) * .5) m.age = m.life;
          break;
        case 'puff':
          m.x += m.vx * k;
          m.y += m.vy * k;
          m.vx *= pow(.94, k).toDouble();
          m.vy *= pow(.94, k).toDouble();
          break;
        default: // petal, snowbit, dust: little ballistic flutters
          m.vy += (m.kind == 'petal' ? .035 : .09) * u * k;
          m.vx *= pow(.985, k).toDouble();
          m.x += (m.vx + (m.kind == 'petal' ? sin(m.age / 180 + m.phase) * .3 * u : 0)) * k;
          m.y += m.vy * k;
          if (m.y > _floorTop + u * 3 && m.vy > 0) m.age = m.life;
      }
    }
    _motes.removeWhere((m) => m.age >= m.life);
    _shoots.removeWhere((s) => now - s.t0 > s.dur);
  }

  // ---------- reactions ----------

  /// A boop on a pet standing at [feet] (stage coordinates).
  void boop(Offset feet) {
    if (_size == Size.zero) return;
    _rustleX = feet.dx / _size.width;
    _rustleDir = _rng.nextBool() ? 1 : -1;
    rustle = 1;
    final u = _u;
    switch (_hab) {
      case 'land':
        for (var i = 0; i < 3 + _rng.nextInt(3); i++) {
          _petal(feet.dx + _rr(-14, 14) * u, _floorTop + u);
        }
        break;
      case 'sea':
        for (var i = 0; i < 6; i++) {
          _bubble(feet.dx + _rr(-16, 16) * u, _floorTop + _rr(0, 3) * u, delay: i * 90.0);
        }
        break;
      case 'sky':
        _cloudKick = 1;
        for (var i = 0; i < 3; i++) {
          _puff(feet.dx + _rr(-12, 12) * u, _floorTop + u, const Color(0x66FFFFFF), big: true);
        }
        break;
      case 'space':
        _shoot();
        break;
      case 'snow':
        for (var i = 0; i < 8; i++) {
          _bit(feet.dx + _rr(-10, 10) * u, _floorTop + u, const Color(0xDDFFFFFF));
        }
        // Trees shake off a little snow.
        for (final t in _lay!.trees) {
          for (var i = 0; i < 2; i++) {
            _motes.add(_Mote('flake', t[0] * _size.width + _rr(-3, 3) * u, _floorTop - t[1] * u * .8, vx: _rr(-.1, .1) * u, vy: _rr(.25, .45) * u, life: 6000, color: const Color(0xCCFFFFFF), phase: _rr(0, 6)));
          }
        }
        break;
    }
  }

  /// A combo or a pixel burst: the scene goes big.
  void combo(Offset feet, double daylight) {
    boop(feet);
    final u = _u;
    switch (_hab) {
      case 'land':
        for (var i = 0; i < 14; i++) {
          _petal(_rr(.05, .95) * _size.width, _floorTop + u);
        }
        break;
      case 'sea':
        for (var i = 0; i < 22; i++) {
          _bubble(_rr(.05, .95) * _size.width, _floorTop + _rr(0, 4) * u, delay: i * 40.0);
        }
        break;
      case 'sky':
        if (daylight >= .5) {
          _rainbowT0 = _now;
        } else {
          for (var i = 0; i < 3; i++) {
            _shoot(delay: i * 220.0);
          }
        }
        break;
      case 'space':
        for (var i = 0; i < 4; i++) {
          _shoot(delay: i * 180.0);
        }
        break;
      case 'snow':
        if (daylight < .5) {
          _auroraT0 = _now;
        } else {
          for (var i = 0; i < 18; i++) {
            _bit(_rr(.05, .95) * _size.width, _floorTop + u, const Color(0xDDFFFFFF));
          }
        }
        break;
    }
  }

  /// The pet thumped down after a toss at stage x.
  void land(double x) {
    if (_size == Size.zero) return;
    _rustleX = x / _size.width;
    rustle = 1;
    final c = switch (_hab) {
      'sea' => const Color(0x998A7E5A),
      'snow' => const Color(0xCCFFFFFF),
      'sky' => const Color(0x88FFFFFF),
      'space' => const Color(0x886A6290),
      _ => const Color(0x8890B070),
    };
    for (var i = 0; i < 5; i++) {
      _puff(x + _rr(-6, 6) * _u, _floorTop + _rr(1, 3) * _u, c, dir: i.isEven ? -1 : 1);
    }
    if (_hab == 'sea') {
      for (var i = 0; i < 4; i++) {
        _bubble(x + _rr(-8, 8) * _u, _floorTop, delay: i * 70.0);
      }
    }
  }

  /// A toss: things sway the way the pet flew.
  void toss(double dir) {
    rustle = max(rustle, .7);
    _rustleDir = dir.sign == 0 ? 1 : dir.sign;
    _rustleX = .5;
    if (_hab == 'sky') _cloudKick = 1;
  }

  void _bubble(double x, double y, {double delay = 0}) {
    _motes.add(_Mote('bubble', x, y, vy: -_rr(.3, .6) * _u, life: 9000 + delay, color: const Color(0x88BFE8FF), size: _rng.nextDouble() < .3 ? 1 : .6, phase: _rr(0, 6))..age = -delay);
  }

  void _petal(double x, double y, {bool gentle = false}) {
    const cols = [Color(0xCCFF8FB1), Color(0xCCFFCF4A), Color(0xCC7FC77A), Color(0xCCFFFFFF)];
    _motes.add(_Mote('petal', x, y, vx: _rr(-.6, .6) * _u, vy: -_rr(gentle ? .6 : 1.2, gentle ? 1 : 2.2) * _u, life: 2400, color: cols[_rng.nextInt(cols.length)], phase: _rr(0, 6)));
  }

  void _bit(double x, double y, Color c) {
    _motes.add(_Mote('bit', x, y, vx: _rr(-.9, .9) * _u, vy: -_rr(1.2, 2.4) * _u, life: 1600, color: c));
  }

  void _puff(double x, double y, Color c, {double dir = 0, bool big = false}) {
    _motes.add(_Mote('puff', x, y, vx: (dir == 0 ? _rr(-.4, .4) : dir * _rr(.4, .9)) * _u, vy: -_rr(.1, .4) * _u, life: big ? 1100 : 700, color: c, size: big ? 1.5 : 1));
  }

  void _shoot({double delay = 0}) {
    if (_size == Size.zero) return;
    final w = _size.width;
    final fromLeft = _rng.nextBool();
    final x = fromLeft ? _rr(.05, .45) * w : _rr(.55, .95) * w;
    final y = _rr(.05, .3) * _size.height;
    final sp = _rr(9, 13) * _u / 16.7;
    _shoots.add(_Shoot(x, y, (fromLeft ? 1 : -1) * sp, sp * .45, _now + delay, 750));
  }

  // ---------- painting ----------

  Still? _still1, _still3, _still5;
  /// False for one-off drawings (the share card), where turning the still
  /// layers into images would only cost time.
  bool rasterize = rasterStills;
  String _stillKey = '';

  /// Paints the scene. The still parts (sky bands, sun/moon, planet, hills,
  /// pines, floor) are recorded once into pictures and replayed; only the
  /// moving parts (stars, clouds, grass, seaweed, motes...) are drawn per frame.
  void paint(Canvas c, Size size, String hab, double daylight, double now, {bool reduce = false}) {
    if (size.isEmpty) return;
    _layout(hab);
    final key = '$hab|${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}|${daylight.toStringAsFixed(3)}|$_floorTop|${_size == size}';
    if (key != _stillKey || _still1 == null) {
      _stillKey = key;
      _still1?.dispose();
      _still3?.dispose();
      _still5?.dispose();
      _still1 = _record(size, hab, daylight, 1);
      _still3 = _record(size, hab, daylight, 3);
      _still5 = _record(size, hab, daylight, 5);
    }
    _still1!.draw(c);
    _paintLayer(c, size, hab, daylight, now, reduce, 2);
    _still3!.draw(c);
    _paintLayer(c, size, hab, daylight, now, reduce, 4);
    _still5!.draw(c);
    _paintLayer(c, size, hab, daylight, now, reduce, 6);
  }

  Still _record(Size size, String hab, double daylight, int layer) =>
      Still.record(size, (c) => _paintLayer(c, size, hab, daylight, 0, true, layer), raster: rasterize);

  void _paintLayer(Canvas c, Size size, String hab, double daylight, double now, bool reduce, int layer) {
    final b = RectBatch(c);
    _paintLayerInto(c, b, size, hab, daylight, now, reduce, layer);
    b.flush();
  }

  void _paintLayerInto(Canvas c, RectBatch b, Size size, String hab, double daylight, double now, bool reduce, int layer) {
    final lay = _layout(hab);
    final u = unitFor(size);
    final floorTop = _floorTop > 0 && _size == size ? _floorTop : (size.height * .74 / u).round() * u;
    final d = daylight.clamp(0.0, 1.0).toDouble();
    final night = _night[hab] ?? _night['land']!;
    final day = _day[hab] ?? _day['land']!;
    final pal = night.lerp(day, d);
    final glow = hab == 'space' || hab == 'sea' ? 0.0 : 4 * d * (1 - d);
    final t = reduce ? 0.0 : now;
    final p = Paint()..isAntiAlias = false;
    final w = size.width;

    const bands = 12;
    Color skyAt(double y) {
      final f = (y / floorTop).clamp(0.0, 1.0).toDouble();
      var col = Color.lerp(pal.top, pal.bottom, (f * (bands - 1)).floor() / (bands - 1))!;
      if (glow > 0) col = Color.lerp(col, _dusk, glow * .35 * f)!;
      return col;
    }

    void px(double x, double y, double pw, double ph, Color col) {
      p.color = col;
      b.add(Rect.fromLTWH((x / u).round() * u, (y / u).round() * u, pw, ph), p.color);
    }

    void disk(double cx, double cy, int r, Color col) {
      p.color = col;
      final x0 = (cx / u).round() * u, y0 = (cy / u).round() * u;
      for (var dy = -r; dy <= r; dy++) {
        final hw = sqrt(r * r - dy * dy).floor();
        b.add(Rect.fromLTWH(x0 - hw * u, y0 + dy * u, (2 * hw + 1) * u, u), p.color);
      }
    }

    void mask(List<String> rows, double x, double y, Color col, [double s = 1]) {
      p.color = col;
      final cs = u * s;
      final x0 = (x / u).round() * u, y0 = (y / u).round() * u;
      for (var ry = 0; ry < rows.length; ry++) {
        final row = rows[ry];
        var run = -1;
        for (var rx = 0; rx <= row.length; rx++) {
          final on = rx < row.length && row[rx] == 'X';
          if (on && run < 0) run = rx;
          if (!on && run >= 0) {
            b.add(Rect.fromLTWH(x0 + run * cs, y0 + ry * cs, (rx - run) * cs, cs), p.color);
            run = -1;
          }
        }
      }
    }

    if (layer == 1) {
    // Sky in pixel bands.
    final bh = (floorTop / bands / u).ceil() * u;
    for (var i = 0; i < bands; i++) {
      final f = i / (bands - 1);
      var col = Color.lerp(pal.top, pal.bottom, f)!;
      if (glow > 0) col = Color.lerp(col, _dusk, glow * .35 * f)!;
      p.color = col;
      b.add(Rect.fromLTWH(0, i * bh, w, bh + 1), p.color);
    }

    }

    if (layer == 2) {
    // Stars (night, and always in space).
    final starA = hab == 'space' ? 1 - .25 * d : (hab == 'sea' ? 0.0 : 1 - d);
    if (starA > .02) {
      for (final s in lay.stars) {
        final sy = s[1] * floorTop;
        if (sy > floorTop - 4 * u) continue;
        final tw = .5 + .5 * sin(t / (500 + s[2] * 900) + s[2] * 10);
        final a = (starA * (.3 + .6 * tw)).clamp(0.0, 1.0).toDouble();
        final col = const Color(0xFFFFF6D8).withAlpha((a * 255 * .8).round());
        if (s[3] > 0) {
          mask(shapes['spark']!, s[0] * w - u, sy - u, col);
        } else {
          px(s[0] * w, sy, u, u, col);
        }
      }
    }
    }

    if (layer == 3) {
    // Nebula (space).
    if (hab == 'space') {
      final neb = Color.lerp(const Color(0xFF5A6CFF), const Color(0xFFFF6FA8), d)!;
      disk(w * .72, floorTop * .32, (floorTop * .22 / u).round(), neb.withAlpha(16));
      disk(w * .82, floorTop * .22, (floorTop * .14 / u).round(), neb.withAlpha(14));
      disk(w * .3, floorTop * .55, (floorTop * .16 / u).round(), const Color(0xFF8A5CFF).withAlpha(12));
    }
    }

    if (layer == 4) {
    // Aurora (snow at night, or on a combo).
    if (hab == 'snow') {
      final boost = max(0.0, 1 - (now - _auroraT0) / 4000);
      final a = ((1 - d) * .55 + boost * .9).clamp(0.0, 1.0).toDouble();
      if (a > .03) {
        for (var x = 0.0; x < w; x += u) {
          final y = floorTop * .2 + sin(x / w * 2 * pi * 1.4 + t / 2200) * floorTop * .06 + sin(x * .02 + t / 1300) * u * 2;
          final hgt = (4 + 3 * sin(x / w * 9 + t / 1700)).roundToDouble() * u;
          px(x, y, u, hgt, const Color(0xFF5BFFB0).withAlpha((a * 50).round()));
          px(x, y + hgt, u, u * 2, const Color(0xFF8F7BFF).withAlpha((a * 36).round()));
        }
      }
    }
    }

    if (layer == 3) {
    // Sun or moon.
    if (hab != 'sea' && hab != 'space') {
      final cx = w * .82, cy = floorTop * .24;
      final r = max(4, (floorTop * .07 / u).round());
      if (d > .02) {
        disk(cx, cy + (1 - d) * floorTop * .35, r + 2, const Color(0xFFFFD978).withAlpha((d * 26).round()));
        disk(cx, cy + (1 - d) * floorTop * .35, r, const Color(0xFFFFD978).withAlpha((d * 150).round()));
      }
      if (d < .98) {
        final my = cy + d * floorTop * .35;
        disk(cx, my, r, const Color(0xFFE6E1C8).withAlpha(((1 - d) * 170).round()));
        disk(cx + u * 2, my - u, r - 1, skyAt(my).withAlpha(((1 - d) * 255).round()));
      }
    }
    }

    if (layer == 4) {
    // Light rays (sea).
    if (hab == 'sea') {
      final a = (14 + 26 * d).round();
      p.color = const Color(0xFFBFE8FF).withAlpha(a);
      for (var i = 0; i < 3; i++) {
        final x0 = w * (.18 + i * .3) + sin(t / 3000 + i) * w * .03;
        final path = Path()
          ..moveTo(x0, 0)
          ..lineTo(x0 + w * .07, 0)
          ..lineTo(x0 + w * .16, floorTop)
          ..lineTo(x0 + w * .05, floorTop)
          ..close();
        b.flush();
        c.drawPath(path, p);
      }
    }
    }

    if (layer == 3) {
    // Planet (space).
    if (hab == 'space') {
      final cx = w * .2, cy = floorTop * .26;
      final r = max(5, (floorTop * .09 / u).round());
      void ring(bool front) {
        final rx = r * 1.9, ry = r * .45;
        for (var a = 0.0; a < 2 * pi; a += .06) {
          if ((sin(a) > 0) != front) continue;
          px(cx + cos(a) * rx * u, cy + sin(a) * ry * u, u, u, const Color(0xFFB89A5E).withAlpha(150));
        }
      }

      ring(false);
      disk(cx, cy, r, const Color(0xFF6E5A96));
      disk(cx + u * (r * .35), cy + u * (r * .2), (r * .7).round(), const Color(0xFF5E4C84));
      ring(true);
    }
    }

    if (layer == 4) {
    // Rainbow (sky combo, daytime).
    final rb = now - _rainbowT0;
    if (hab == 'sky' && rb < 2800) {
      final a = (rb < 300 ? rb / 300 : (rb > 2000 ? 1 - (rb - 2000) / 800 : 1.0)).clamp(0.0, 1.0).toDouble();
      const cols = [Color(0xFFFF6B6B), Color(0xFFFFB36B), Color(0xFFFFE36B), Color(0xFF7FE38A), Color(0xFF6BB8FF), Color(0xFFB08CFF)];
      final rr0 = w * .46;
      final sp = Paint()
        ..isAntiAlias = false
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 1.6;
      for (var i = 0; i < cols.length; i++) {
        sp.color = cols[i].withAlpha((a * 110).round());
        final rad = rr0 - i * u * 1.6;
        b.flush();
        c.drawArc(Rect.fromCircle(center: Offset(w / 2, floorTop + u * 4), radius: rad), pi, pi, false, sp);
      }
    }
    }

    if (layer == 4) {
    // Clouds (land, sky; dimmer at night).
    if (hab == 'land' || hab == 'sky') {
      const c1 = ['...XXX......', '..XXXXX.XX..', '.XXXXXXXXXX.', 'XXXXXXXXXXXX'];
      const c2 = ['....XX....', '..XXXXXX..', 'XXXXXXXXXX'];
      final base = hab == 'sky' ? Color.lerp(const Color(0xFF5C5A94), const Color(0xFFE3E1FA), d)! : Color.lerp(const Color(0xFF3A3866), const Color(0xFFC9D0F0), d)!;
      for (final cl in lay.clouds) {
        final shape = cl[3] == 0 ? c1 : c2;
        final s = cl[4] == 0 ? 1.0 : 1.5;
        final cw = shape[0].length * u * s;
        final speed = cl[1] * (1 + _cloudKick * 6);
        final x = ((cl[2] * (w + cw) + t * speed * u / 16.7 * .5) % (w + cw)) - cw;
        final a = (cl[4] == 0 ? .35 : .55) * (hab == 'sky' ? 1 : .8);
        mask(shape, x, cl[0] * floorTop, base.withAlpha((a * 255).round()), s);
      }
    }
    }

    if (layer == 4) {
    // Birds (sky, daytime).
    if (hab == 'sky' && d > .3) {
      for (var i = 0; i < 2; i++) {
        final x = ((t / 40 + i * w * .45) % (w + 40)) - 20;
        final y = floorTop * (.42 + i * .08) + sin(t / 400 + i) * u;
        final flap = ((t / 220 + i).floor() % 2) == 0;
        final col = const Color(0xFF2A2850).withAlpha((d * 150).round());
        px(x, y + (flap ? 0 : u), u, u, col);
        px(x + u, y + u, u, u, col);
        px(x + 2 * u, y + (flap ? 0 : u), u, u, col);
      }
    }
    }

    if (layer == 5) {
    // Hills (land).
    if (hab == 'land') {
      p.color = pal.far;
      for (var x = 0.0; x < w; x += u) {
        final f = x / w;
        final hh = (floorTop * (.13 + .06 * sin(f * 2 * pi * 1.2 + lay.seedA) + .03 * sin(f * 2 * pi * 2.7 + lay.seedB)) / u).round() * u;
        b.add(Rect.fromLTWH(x, floorTop - hh, u, hh), p.color);
      }
    }
    }

    if (layer == 5) {
    // Pines (snow), with snowy caps.
    if (hab == 'snow') {
      for (final tr in lay.trees) {
        final cx = (tr[0] * w / u).round() * u;
        final th = tr[1].toInt();
        for (var k = 0; k < th; k++) {
          final half = (k * .62).floor() - (k % 4 == 3 ? 2 : 0);
          final y = floorTop - (th + 2 - k) * u;
          px(cx - half * u, y, (2 * half + 1) * u, u, pal.far);
          if (k % 4 == 0 && k > 0) {
            px(cx - half * u, y, u * 2, u, const Color(0xFFDDE6F7).withAlpha(140));
            px(cx + (half - 1) * u, y, u * 2, u, const Color(0xFFDDE6F7).withAlpha(140));
          }
        }
        px(cx - u, floorTop - 2 * u, 3 * u, 2 * u, Color.lerp(pal.far, Colors.black, .3)!);
      }
    }
    }

    if (layer == 5) {
    // Floor.
    p.color = pal.floor;
    b.add(Rect.fromLTWH(0, floorTop, w, size.height - floorTop), p.color);
    p.color = pal.edge;
    b.add(Rect.fromLTWH(0, floorTop, w, u), p.color);
    for (final s in lay.specks) {
      final sy = floorTop + u * 2 + s[1] * (size.height - floorTop - u * 3);
      px(s[0] * w, sy, u * (s[2] > .7 ? 2 : 1), u, (s[2] > .5 ? pal.edge : Color.lerp(pal.floor, Colors.black, .25)!).withAlpha(150));
    }
    }

    if (layer == 5) {
    // Cloud-top floor (sky) and snow drifts.
    if (hab == 'sky' || hab == 'snow') {
      // Soft rounded mounds: a light rim, then the body one pixel lower.
      for (final b in lay.bumps) {
        disk(b[0] * w, floorTop + u * 2, b[1].toInt(), pal.edge);
      }
      for (final b in lay.bumps) {
        disk(b[0] * w, floorTop + u * 3, b[1].toInt(), pal.floor);
      }
    }
    }

    if (layer == 6) {
      // Snow sparkles (twinkle).
      if (hab == 'snow') {
        for (var i = 0; i < lay.specks.length; i += 3) {
          final s = lay.specks[i];
          final tw = .5 + .5 * sin(t / 400 + s[2] * 20);
          if (tw > .85) px(s[0] * w, floorTop + u * 2 + s[1] * (size.height - floorTop) * .6, u, u, const Color(0xFFFFFFFF).withAlpha(200));
        }
      }
    }

    if (layer == 5) {
    // Craters (space).
    if (hab == 'space') {
      for (final cr in lay.craters) {
        final cx = cr[0] * w, cy = floorTop + u * 2 + cr[1] * (size.height - floorTop - u * 4);
        final cw = cr[2];
        px(cx - cw / 2 * u, cy, cw * u, u, pal.edge.withAlpha(170));
        px(cx - (cw / 2 - 1) * u, cy + u, (cw - 2) * u, u * 2, Color.lerp(pal.floor, Colors.black, .35)!);
      }
    }
    }

    double sway(double fx, double i) {
      final near = exp(-pow((fx - _rustleX) / .3, 2));
      return sin(t / 850 + i * 1.7) * .7 + (reduce ? 0 : rustle * near * (sin(t / 70 + i) * 1.6 + _rustleDir * 1.4));
    }

    if (layer == 6) {
    // Grass and flowers (land).
    if (hab == 'land') {
      final blade = Color.lerp(const Color(0xFF2A5236), const Color(0xFF5DA060), d)!;
      for (var i = 0; i < lay.tufts.length; i++) {
        final tf = lay.tufts[i];
        final lean = sway(tf[0], i.toDouble());
        final bx = tf[0] * w;
        for (var b = 0; b < tf[1]; b++) {
          final hb = (tf[2] + (b % 2)).toInt();
          for (var k = 1; k <= hb; k++) {
            final off = (lean * pow(k / hb, 1.5)).round() * u;
            px(bx + (b - tf[1] / 2) * u * 1.5 + off, floorTop - k * u, u, u, blade);
          }
        }
      }
      const fc = [Color(0xFFFF8FB1), Color(0xFFFFCF4A), Color(0xFFE8E4FF)];
      for (var i = 0; i < lay.flowers.length; i++) {
        final fl = lay.flowers[i];
        final hb = fl[1].toInt();
        final lean = sway(fl[0], i + 9.0);
        final fx = fl[0] * w;
        for (var k = 1; k <= hb; k++) {
          px(fx + (lean * pow(k / hb, 1.5)).round() * u, floorTop - k * u, u, u, blade);
        }
        final top = fx + lean.round() * u;
        final col = fc[fl[2].toInt()].withAlpha((150 + 80 * d).round());
        px(top - u, floorTop - (hb + 1) * u, u * 3, u, col);
        px(top, floorTop - (hb + 2) * u, u, u * 3, col);
      }
    }
    }

    if (layer == 6) {
    // Seaweed, shell and rock (sea).
    if (hab == 'sea') {
      for (var i = 0; i < lay.weeds.length; i++) {
        final wd = lay.weeds[i];
        final hb = wd[1].toInt();
        final bx = wd[0] * w;
        final near = exp(-pow((wd[0] - _rustleX) / .3, 2));
        for (var k = 1; k <= hb; k++) {
          final f = k / hb;
          final off = (sin(t / 1100 + wd[2] + k * .45) * f * 2.2 + (reduce ? 0 : rustle * near * (sin(t / 90 + i) * 2 + _rustleDir) * f)).round() * u;
          final col = Color.lerp(const Color(0xFF1F5A48), const Color(0xFF3E8C66), d * (.6 + .4 * f))!;
          px(bx + off, floorTop - k * u, u * (k < hb * .7 ? 2 : 1), u, col);
        }
      }
      // Shell.
      mask(['.XXX.', 'XXXXX', 'X.X.X'], w * .62, floorTop + u * 3, const Color(0xFFE0B6A0).withAlpha(170));
      // Rock.
      mask(['..XXXX..', '.XXXXXXX', 'XXXXXXXX'], w * .33, floorTop - u, Color.lerp(pal.floor, Colors.black, .35)!);
    }
    }

    if (layer == 6) {
    // Shooting stars.
    for (final s in _shoots) {
      final el = now - s.t0;
      if (el < 0) continue;
      final hx = s.x + s.vx * el, hy = s.y + s.vy * el;
      final fade = (1 - el / s.dur).clamp(0.0, 1.0).toDouble();
      for (var i = 0; i < 8; i++) {
        final a = (fade * (1 - i / 8) * 230).round();
        final step = i * u * 1.2;
        final len = sqrt(s.vx * s.vx + s.vy * s.vy);
        px(hx - s.vx / len * step, hy - s.vy / len * step, u, u, const Color(0xFFFFF3B0).withAlpha(a));
      }
    }
    }

    if (layer == 6) {
    // Motes.
    for (final m in _motes) {
      if (m.age < 0) continue;
      final f = m.age / m.life;
      switch (m.kind) {
        case 'bubble':
          final a = (min(1.0, m.age / 300) * (1 - max(0.0, (f - .85) / .15)) * m.color.a * 255).round();
          final rows = m.size < 1 ? const ['XX', 'XX'] : shapes['bubble']!;
          mask(rows, m.x, m.y, m.color.withAlpha(a));
          break;
        case 'puff':
          final r = (1 + f * 2.5 * m.size).round();
          disk(m.x, m.y, r, m.color.withAlpha(((1 - f) * m.color.a * 255).round()));
          break;
        default:
          final a = ((1 - max(0.0, (f - .7) / .3)) * m.color.a * 255).round();
          px(m.x, m.y, u * m.size, u * m.size, m.color.withAlpha(a));
      }
    }
    }

  }
}

/// Paints a scene with its own [SceneFx]; used by the widget preview.
class ScenePainter extends CustomPainter {
  final SceneFx fx;
  final String habitat;
  final double daylight;
  final ValueNotifier<double> clock;
  final bool reduce;
  ScenePainter({required this.fx, required this.habitat, required this.daylight, required this.clock, this.reduce = false}) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) => fx.paint(canvas, size, habitat, daylight, clock.value, reduce: reduce);

  @override
  bool shouldRepaint(covariant ScenePainter old) => true;
}
