import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/config.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/sfx.dart';
import '../core/tokens.dart';
import 'moves.dart';
import '../core/widget_bridge.dart';
import 'particles.dart';
import 'scene.dart';

typedef LineSource = Line Function();

/// The interactive home of one pet.
///
/// Interactions: tap = boop (move, particles, sound, line) · 5 fast taps =
/// pixel burst · rapid boops build combos · hold = petting (hearts, purr,
/// then a cheesy line) · drag = pick up, release to toss (bounces) ·
/// hover = leans towards the pointer · left alone it fidgets, then dozes
/// off; a tap wakes it. Enter/Space boop when focused.
class PetStage extends StatefulWidget {
  final Pet pet;
  final String displayName;
  final LineSource nextLine;
  final LineSource cheesyLine;
  final VoidCallback onBoop;
  final double radius;

  /// Called with every line the pet says (for the share card).
  final ValueChanged<Line>? onLine;

  const PetStage({
    super.key,
    required this.pet,
    required this.displayName,
    required this.nextLine,
    required this.cheesyLine,
    required this.onBoop,
    this.radius = 22,
    this.onLine,
  });

  @override
  State<PetStage> createState() => _PetStageState();
}

class _BurstPx {
  final int hx, hy;
  final Color c;
  double dx = 0, dy = 0, ox = 0, oy = 0;
  double vx, vy;
  _BurstPx(this.hx, this.hy, this.c, this.vx, this.vy);
}

const _wakeLines = ['Huh? I\'m up!', 'Five more minutes...', 'I was just resting my eyes.', 'Who? What? Oh, hi!', 'I dreamt about you. And snacks.'];
const _tossLines = ['Wheee!', 'Again! Again!', 'I can fly!', 'Weeeee!', 'That was fun!'];

class _PetStageState extends State<PetStage> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _rng = Random();
  Duration _last = Duration.zero;

  // Frame pacing: the ticker runs only while something is moving. When the
  // stage is calm it stops, and a timer wakes it for the next ambient frame
  // (20fps for gentle motion, 10fps for a still scene). Every running ticker
  // frame makes Flutter composite the whole screen, so this is the big win.
  final Stopwatch _clock = Stopwatch()..start();
  Duration _lastClock = Duration.zero;
  Timer? _ambient;

  void _wake() {
    _ambient?.cancel();
    _ambient = null;
    if (!_ticker.isActive && mounted) _ticker.start();
  }

  /// 2 = every frame, 1 = 20fps, 0 = 10fps.
  int get _activity {
    if (_move != null || _burst != null || _flying || _dragging || _petting || _returnFrom != null) return 2;
    if ((_lean - _leanTarget).abs() > .05 || _dragTilt.abs() > .05) return 2;
    if (_line != null && _now - _lineT0 < 220) return 2;
    var level = _scene.activity;
    for (final p in _parts) {
      if (p.kind != 'z') return 2;
      level = 1;
    }
    if (_sleeping) level = max(level, 1);
    return level;
  }
  double _now = 0;
  Size _size = Size.zero;
  bool _reduce = false;
  bool _focused = false;

  // Frames repaint through this notifier; the widget tree rebuilds only when
  // something on top of the stage changes (see _overlaySig).
  final ValueNotifier<int> _frame = ValueNotifier(0);
  late final _StagePainter _painter = _StagePainter(this, _frame);
  Object? _overlaySig;

  // The pet's sprite recorded once per cell size (and seam padding), then
  // replayed every frame instead of ~150 separate rectangles.
  final Map<String, ui.Picture> _spritePics = {};
  ui.Picture spritePicture(double cell, double pad) {
    final key = '${widget.pet.id}|$cell|$pad';
    return _spritePics.putIfAbsent(key, () {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      final paint = Paint()..isAntiAlias = false;
      for (final px in widget.pet.cells) {
        paint.color = px.color;
        c.drawRect(Rect.fromLTWH(px.x * cell, px.y * cell, cell + pad, cell + pad), paint);
      }
      return rec.endRecording();
    });
  }

  Move? _move;
  double _moveT0 = 0;
  double _moveAmp = 1;

  final List<Particle> _parts = [];
  List<_BurstPx>? _burst;
  double _burstT0 = 0;

  Offset _off = Offset.zero;
  Offset _vel = Offset.zero;
  bool _dragging = false;
  bool _flying = false;
  Offset? _returnFrom;
  double _returnT0 = 0;
  double _dragTilt = 0;

  bool _petting = false;
  bool _petBubble = false;
  double _petT0 = 0;
  double _lastHeart = 0;
  double _lastPurr = 0;

  bool _sleeping = false;
  double _lastInteract = 0;
  double _nextFidget = 4000;
  double _lastZ = 0;
  double _lean = 0;
  double _leanTarget = 0;

  Line? _line;
  double _lineT0 = -1e9;
  double _lineDur = 0;
  String? _pendingAnswer;

  final List<double> _taps = [];
  double _lastBoop = -1e9;
  int _combo = 0;
  String? _badge;
  double _badgeT0 = -1e9;

  final SceneFx _scene = SceneFx();
  double _daylight = sceneDaylight();
  double _lastDaylight = 0;

  double _rr(double a, double b) => a + _rng.nextDouble() * (b - a);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    WidgetBridge.openedLine.addListener(_takeOpenedLine);
    // After the first frame, so the share button (built later) sees the line.
    WidgetsBinding.instance.addPostFrameCallback((_) => _takeOpenedLine());
  }

  /// Opened from a home-screen widget: keep saying what the widget said.
  void _takeOpenedLine() {
    final o = WidgetBridge.openedLine.value;
    if (o == null || !mounted || o.$1 != widget.pet.id) return;
    WidgetBridge.openedLine.value = null;
    _show(o.$2);
    _pendingAnswer = o.$2.answer;
  }

  @override
  void didUpdateWidget(PetStage old) {
    super.didUpdateWidget(old);
    _wake();
    if (old.pet.id != widget.pet.id) {
      _move = null;
      _parts.clear();
      _burst = null;
      _off = Offset.zero;
      _vel = Offset.zero;
      _flying = false;
      _returnFrom = null;
      _sleeping = false;
      _line = null;
      _pendingAnswer = null;
      _taps.clear();
      _combo = 0;
      _lastInteract = _now;
      _scene.reset();
    }
  }

  @override
  void dispose() {
    _ambient?.cancel();
    WidgetBridge.openedLine.removeListener(_takeOpenedLine);
    _ticker.dispose();
    _frame.dispose();
    for (final p in _spritePics.values) {
      p.dispose();
    }
    super.dispose();
  }

  // ---------- geometry ----------
  double get _cell {
    final s = min(_size.height * 0.42, _size.width * 0.46);
    return max(3, (s / 16).floor()).toDouble();
  }

  double get _spriteW => _cell * widget.pet.gridW;
  double get _spriteH => _cell * widget.pet.gridH;
  double get _f => _spriteW / 160; // design px -> real px
  Offset get _pivot => Offset(_size.width / 2, _size.height - max(18.0, _size.height * 0.09));
  Offset get _spriteTop => _pivot + _off + Offset(0, -_spriteH - 6);
  Offset get _spriteCenter => _pivot + _off + Offset(0, -_spriteH / 2);

  // ---------- loop ----------
  void _tick(Duration e) {
    final nowClock = _clock.elapsed;
    final raw = (nowClock - _lastClock).inMicroseconds / 1000.0;
    _lastClock = nowClock;
    _last = e;
    if (raw <= 0 || _size == Size.zero) return;
    // Ambient frames are up to 100ms apart; keep time honest but cap jumps.
    final dt = min(raw, 120.0);
    _now += dt;
    final k = dt / 16.7;
    if (_now - _lastDaylight > 30000) {
      _daylight = sceneDaylight();
      _lastDaylight = _now;
    }
    _scene.step(dt, _now, _size, widget.pet.habitat, .74, _reduce, _daylight);

    if (_move != null && _now - _moveT0 > _move!.ms) _move = null;

    for (final p in _parts) {
      p.step(dt, k);
    }
    _parts.removeWhere((p) => !p.alive || p.y > _size.height + 20);
    if (_parts.length > 160) _parts.removeRange(0, _parts.length - 160);

    final b = _burst;
    if (b != null) {
      final t = _now - _burstT0;
      if (t > 1080) {
        _burst = null;
        _start('land');
      } else {
        final sc = _cell / 5;
        for (final d in b) {
          if (t < 520) {
            d.vy += .32 * k * sc;
            d.vx *= pow(.985, k).toDouble();
            d.dx += d.vx * k;
            d.dy += d.vy * k;
            d.ox = d.dx;
            d.oy = d.dy;
          } else {
            final u = min(1.0, (t - 520) / 560);
            final ease = 1 - pow(1 - u, 3).toDouble();
            d.dx = d.ox * (1 - ease);
            d.dy = d.oy * (1 - ease);
          }
        }
      }
    }

    if (_flying) _stepFling(k);

    final rf = _returnFrom;
    if (rf != null) {
      final t = min(1.0, (_now - _returnT0) / 700);
      final ease = 1 - pow(1 - t, 3).toDouble();
      _off = Offset.lerp(rf, Offset.zero, ease)!;
      _dragTilt = sin(t * pi * 4) * 8 * (1 - t);
      if (t >= 1) {
        _returnFrom = null;
        _dragTilt = 0;
      }
    } else if (!_dragging && !_flying) {
      _dragTilt *= pow(.8, k).toDouble();
    }

    if (_petting) {
      final held = _now - _petT0;
      if (_now - _lastHeart > 170) {
        _lastHeart = _now;
        final top = _spriteTop;
        _parts.add(Particle(kind: 'heart', color: palettes['heart']![_rng.nextInt(2)], x: top.dx + _rr(-_spriteW / 2, _spriteW / 2), y: top.dy + _rr(0, 20), vx: _rr(-.5, .5), vy: _rr(-1.6, -1), sway: _rr(0, 6)));
      }
      if (_now - _lastPurr > 700) {
        _lastPurr = _now;
        Sfx.i.play('purr', volume: .45);
      }
      if (!_petBubble && held > 650) {
        _petBubble = true;
        _show(Line('being petted', catMeta[Cat.sound]!.dot, '${widget.pet.soundLine}...'));
      }
    }

    if (!_sleeping && !_petting && !_dragging && !_flying && _returnFrom == null && _burst == null && _move == null && _now - _lastInteract > Tuning.sleepAfterMs) {
      _sleeping = true;
      _lastZ = _now - 2000;
    }
    if (_sleeping && _now - _lastZ > 1600 && !_reduce) {
      _lastZ = _now;
      final top = _spriteTop;
      _parts.add(Particle(kind: 'z', color: palettes['z']![0], x: top.dx + _spriteW * .25, y: top.dy + 10, vx: .7, vy: -.75, life: 1900, grow: true));
    }
    if (!_sleeping && !_reduce && _move == null && !_petting && !_dragging && !_flying && _returnFrom == null && _burst == null && _now > _nextFidget) {
      final options = widget.pet.moves.where((m) => m != 'teleport' && moves.containsKey(m)).toList();
      if (options.isNotEmpty) _start(options[_rng.nextInt(options.length)], amp: .45);
      _nextFidget = _now + _rr(4000, 9000);
    }

    _lean += (_leanTarget - _lean) * min(1.0, .12 * k);
    if (_badge != null && _now - _badgeT0 > 1400) _badge = null;

    if (!mounted) return;
    _frame.value++;
    // Calm stage: stop ticking and come back for the next ambient frame.
    final level = _activity;
    if (level < 2 && !_reduce) {
      _ticker.stop();
      _ambient?.cancel();
      _ambient = Timer(Duration(milliseconds: level == 1 ? 50 : 100), () {
        _ambient = null;
        if (mounted && !_ticker.isActive) _ticker.start();
      });
    } else if (_reduce && level < 2) {
      _ticker.stop();
      _ambient?.cancel();
      _ambient = Timer(const Duration(milliseconds: 500), () {
        _ambient = null;
        if (mounted && !_ticker.isActive) _ticker.start();
      });
    }
    // Rebuild widgets only when the overlay (bubble pop-in, badge, sleep
    // note, cursor) actually changes, not 60 times a second.
    final lt = _now - _lineT0;
    final sig = Object.hash(_line, _line == null ? 0 : (lt < 0 ? -1 : (lt < 200 ? (lt / 200 * 3).floor() : 3)), _badge, _sleeping, _dragging, _size);
    if (sig != _overlaySig) {
      _overlaySig = sig;
      setState(() {});
    }
  }

  double get _minX => -(_size.width / 2 - _spriteW / 2 - 8);
  double get _maxX => -_minX;
  double get _minY => -(_pivot.dy - _spriteH - 8);

  void _stepFling(double k) {
    _vel = Offset(_vel.dx, _vel.dy + 1.0 * k);
    var o = _off + _vel * k;
    var v = _vel;
    if (o.dx < _minX) {
      o = Offset(_minX, o.dy);
      v = Offset(-v.dx * .6, v.dy);
    } else if (o.dx > _maxX) {
      o = Offset(_maxX, o.dy);
      v = Offset(-v.dx * .6, v.dy);
    }
    if (o.dy < _minY) {
      o = Offset(o.dx, _minY);
      v = Offset(v.dx, -v.dy * .5);
    }
    if (o.dy >= 0) {
      o = Offset(o.dx, 0);
      if (v.dy > 3) {
        if (v.dy > 7) {
          Sfx.i.play('thud', volume: .5);
          Sfx.i.thump();
          _start('land');
          _scene.land(_pivot.dx + o.dx);
        }
        v = Offset(v.dx * .8, -v.dy * .45);
      } else {
        v = Offset(v.dx * pow(.85, k).toDouble(), 0);
      }
    }
    _off = o;
    _vel = v;
    _dragTilt = (v.dx * 2).clamp(-25.0, 25.0).toDouble();
    if (o.dy >= 0 && v.dy == 0 && v.dx.abs() < .4) {
      _flying = false;
      _startReturn();
    }
  }

  void _startReturn() {
    if (_off == Offset.zero) return;
    _returnFrom = _off;
    _returnT0 = _now;
  }

  // ---------- actions ----------
  void _interact() {
    _wake();
    _lastInteract = _now;
    _nextFidget = max(_nextFidget, _now + 5000);
  }

  void _start(String name, {double amp = 1}) {
    if (_reduce) return;
    _move = moveNamed(name);
    _moveT0 = _now;
    _moveAmp = amp;
  }

  void _spawn(String kind, {bool big = false}) {
    if (_reduce) return;
    _parts.addAll(spawn(kind, _spriteTop, _spriteCenter, _size, big: big, rng: _rng));
  }

  void _show(Line l) {
    _wake();
    _line = l;
    widget.onLine?.call(l);
    _lineT0 = _now;
    if (l.tag == 'sound' || l.tag == 'being petted' || l.tag == 'surprise') {
      _lineDur = 1300;
    } else if (l.answer != null) {
      _lineDur = 9000;
    } else {
      _lineDur = min(6000, 1600 + 45.0 * l.text.length);
    }
  }

  void _boop() {
    _interact();
    widget.onBoop();
    Sfx.i.tick();

    if (_sleeping) {
      _sleeping = false;
      _start('wake');
      _scene.boop(_pivot + _off);
      Sfx.i.play('yawn', volume: .6);
      _show(Line('just woke up', catMeta[Cat.sound]!.dot, _wakeLines[_rng.nextInt(_wakeLines.length)]));
      return;
    }

    _taps.add(_now);
    _taps.removeWhere((t) => _now - t > Tuning.burstWindowMs);
    if (_taps.length >= Tuning.burstTaps && _burst == null) {
      _taps.clear();
      _pixelBurst();
      _scene.combo(_pivot + _off, _daylight);
      _spawn('star', big: true);
      Sfx.i.play('boom', volume: .6);
      _show(const Line('surprise', Color(0xFFFFCF4A), 'ta-da!'));
      return;
    }

    _combo = _now - _lastBoop < Tuning.comboGapMs ? _combo + 1 : 1;
    _lastBoop = _now;
    final comboHit = _combo > 1 && _combo % Tuning.comboEvery == 0;
    if (comboHit) {
      _badge = 'combo ×$_combo';
      _badgeT0 = _now;
      _spawn('spark', big: true);
      Sfx.i.play('combo', volume: .55);
    }

    final moveName = _pickMove();
    if (moveName == 'teleport') {
      _pixelBurst();
    } else {
      _start(moveName);
    }
    _spawn(widget.pet.particles);
    if (comboHit) {
      _scene.combo(_pivot + _off, _daylight);
    } else {
      _scene.boop(_pivot + _off);
    }
    if (!comboHit) Sfx.i.play(widget.pet.sound);

    final pending = _pendingAnswer;
    if (pending != null) {
      _pendingAnswer = null;
      _show(Line('answer', catMeta[Cat.riddle]!.dot, pending));
      return;
    }
    final l = widget.nextLine();
    _show(l);
    if (l.answer != null) _pendingAnswer = l.answer;
  }

  String _pickMove() {
    final ms = widget.pet.moves;
    if (ms.isEmpty) return 'hop';
    if (ms.length == 1 || _rng.nextDouble() < .6) return ms.first;
    return ms[1 + _rng.nextInt(ms.length - 1)];
  }

  void _pixelBurst() {
    if (_reduce) return;
    final sc = _cell / 5;
    final gw = widget.pet.gridW / 2 - .5;
    final gh = widget.pet.gridH / 2 - .5;
    _burst = widget.pet.cells
        .map((c) => _BurstPx(c.x, c.y, c.color, ((c.x - gw) * _rr(.3, .9) + _rr(-2, 2)) * sc, ((c.y - gh) * _rr(.3, .9) - _rr(3, 7)) * sc))
        .toList();
    _burstT0 = _now;
    _move = null;
  }

  // ---------- gestures ----------
  void _petStart() {
    _interact();
    if (_sleeping) _sleeping = false;
    _petting = true;
    _petBubble = false;
    _petT0 = _now;
    _lastPurr = _now - 1000;
  }

  void _petEnd() {
    if (!_petting) return;
    _petting = false;
    _interact();
    widget.onBoop();
    _spawn('heart', big: true);
    _scene.boop(_pivot + _off);
    Sfx.i.play(widget.pet.sound);
    _start(widget.pet.signature == 'teleport' ? 'float' : 'squash');
    _show(widget.cheesyLine());
  }

  void _panStart(DragStartDetails d) {
    _interact();
    if (_reduce) return;
    _sleeping = false;
    _dragging = true;
    _flying = false;
    _returnFrom = null;
    _move = null;
  }

  void _panUpdate(DragUpdateDetails d) {
    if (!_dragging) return;
    _interact();
    final o = _off + d.delta;
    _off = Offset(o.dx.clamp(_minX, _maxX).toDouble(), o.dy.clamp(_minY, 0.0).toDouble());
    _dragTilt = (d.delta.dx * 2.5).clamp(-22.0, 22.0).toDouble();
  }

  void _panEnd(DragEndDetails d) {
    if (!_dragging) return;
    _dragging = false;
    _interact();
    _vel = d.velocity.pixelsPerSecond / 60;
    final speed = _vel.distance;
    if (speed > 4 || _off.dy < -4) {
      _flying = true;
      if (speed > 14) {
        widget.onBoop();
        Sfx.i.play('whoosh', volume: .5);
        _scene.toss(_vel.dx);
        _show(Line('sound', catMeta[Cat.sound]!.dot, _tossLines[_rng.nextInt(_tossLines.length)]));
      }
    } else {
      _startReturn();
    }
  }

  // ---------- build ----------
  @override
  Widget build(BuildContext context) {
    _reduce = MediaQuery.of(context).disableAnimations;
    final hab = habitatColor(widget.pet.habitat);
    return LayoutBuilder(builder: (context, box) {
      _size = Size(box.maxWidth, box.maxHeight);
      return FocusableActionDetector(
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            _boop();
            return null;
          }),
        },
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        mouseCursor: _dragging ? SystemMouseCursors.grabbing : SystemMouseCursors.click,
        child: Semantics(
          button: true,
          label: 'Boop ${widget.displayName}',
          hint: 'Hold to pet, drag to toss',
          child: MouseRegion(
            onHover: (e) {
              _wake();
              if (_size.width > 0) _leanTarget = ((e.localPosition.dx - _size.width / 2) / (_size.width / 2)).clamp(-1.0, 1.0) * 7;
            },
            onExit: (_) => _leanTarget = 0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (_) => _boop(),
              onLongPressStart: (_) => _petStart(),
              onLongPressEnd: (_) => _petEnd(),
              onLongPressCancel: _petEnd,
              onPanStart: _panStart,
              onPanUpdate: _panUpdate,
              onPanEnd: _panEnd,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.radius),
                  color: hab,
                  border: _focused ? Border.all(color: C.accent, width: 3) : null,
                  boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 5))],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _painter))),
                    _bubble(),
                    if (_badge != null)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(8)),
                          child: Text(_badge!, style: px(13, w: 700, color: C.onAccent)),
                        ),
                      ),
                    if (_sleeping)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 10,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: C.bar.withAlpha(190), borderRadius: BorderRadius.circular(8)),
                            child: Text('Shh, sleeping. Tap to wake.', textAlign: TextAlign.center, style: px(12, color: C.ink.withAlpha(210))),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _bubble() {
    final l = _line;
    if (l == null) return const SizedBox.shrink();
    final t = _now - _lineT0;
    // The last line stays up until the next tap replaces it.
    if (t < 0) return const SizedBox.shrink();
    double s = 1, o = 1;
    if (t < 200) {
      final step = (t / 200 * 3).floor() / 3;
      s = .6 + .4 * step;
      o = step.clamp(.2, 1.0).toDouble();
    }
    // Text size follows the pet's sprite pixel, so bubble and pet scale
    // together: about 14px on small phones up to 22px on big windows,
    // in 2px steps (Pixelify is crisper at even sizes). Long lines go one step down.
    var fs = ((11.5 + _cell * 0.5) / 2).floorToDouble() * 2;
    if (l.text.length > 90) fs -= 2;
    fs = fs.clamp(14.0, 22.0).toDouble();
    final tagFs = max(10.0, (fs * 0.68).roundToDouble());

    // Sit just above the pet's head (where it rests, so the bubble doesn't
    // chase hops and tosses), leaving room for a hop. Grows upwards and
    // never closer than 12px to the top; if there's barely room above the
    // pet, keep space for a couple of lines and let it overlap.
    final gap = 32 * _f + 8;
    final headY = _pivot.dy - _spriteH;
    final minRoom = fs * 5;
    final bottom = min(_size.height - headY + gap, _size.height - 12 - minRoom).clamp(0.0, _size.height).toDouble();

    return Positioned(
      top: 12,
      left: 12,
      right: 12,
      bottom: bottom,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Opacity(
          opacity: o.clamp(0.0, 1.0).toDouble(),
          child: Transform.scale(
            scale: s,
            alignment: Alignment.bottomCenter,
            child: Semantics(
              liveRegion: true,
              label: '${l.tag}. ${l.text}',
              child: ExcludeSemantics(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Container(
                          constraints: BoxConstraints(maxWidth: min(_size.width * 0.82, fs * 20)),
                          padding: EdgeInsets.fromLTRB(fs * 0.85, fs * 0.45, fs * 0.85, fs * 0.6),
                          decoration: BoxDecoration(
                            color: C.bubble,
                            borderRadius: BorderRadius.circular(fs * 0.6),
                            boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 4))],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(width: tagFs * 0.55, height: tagFs * 0.55, color: l.dot == C.bubble ? C.mute : l.dot),
                                  SizedBox(width: tagFs * 0.45),
                                  Flexible(
                                    child: Text(l.answer != null && _pendingAnswer != null ? '${l.tag} · tap to answer' : l.tag,
                                        style: px(tagFs, w: 700, color: C.onBubbleMute)),
                                  ),
                                ],
                              ),
                              SizedBox(height: fs * 0.12),
                              Text(l.text, textAlign: TextAlign.center, style: px(fs, w: 600, color: C.onBubble, height: 1.3)),
                            ],
                          ),
                        ),
                      ),
                      // Tail pointing down at the pet.
                      CustomPaint(size: Size(fs * 0.9, fs * 0.5), painter: const _TailPainter(C.bubble)),
                    ],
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

/// Speech-bubble tail: a pixel staircase triangle pointing down.
class _TailPainter extends CustomPainter {
  final Color color;
  const _TailPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..isAntiAlias = false;
    const rows = 3;
    final h = size.height / rows;
    for (var r = 0; r < rows; r++) {
      final w = size.width * (rows - r) / rows;
      canvas.drawRect(Rect.fromLTWH((size.width - w) / 2, r * h - 0.5, w, h + 0.5), p);
    }
  }

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.color != color;
}

class _StagePainter extends CustomPainter {
  final _PetStageState s;
  _StagePainter(this.s, Listenable frame) : super(repaint: frame);

  @override
  void paint(Canvas canvas, Size size) {
    final pet = s.widget.pet;
    final cell = s._cell;
    final w = s._spriteW;
    final h = s._spriteH;
    final pivot = s._pivot;
    s._scene.paint(canvas, size, pet.habitat, s._daylight, s._now, reduce: s._reduce);
    final paint = Paint()..isAntiAlias = false;

    // Current pose.
    var kf = KF.id;
    final m = s._move;
    if (m != null) {
      final t = (s._now - s._moveT0) / m.ms;
      kf = m.at(t);
      if (s._moveAmp < 1) kf = kf.soften(s._moveAmp);
    }
    var sx = kf.sx * cos(kf.flip * pi / 180);
    var sy = kf.sy;
    if (s._sleeping) {
      sy *= 1 + .04 * sin(s._now / 600);
      sx *= 1 - .02 * sin(s._now / 600);
    }
    if (s._petting) {
      final q = sin(s._now / 90);
      sx *= 1 + .06 * q;
      sy *= 1 - .06 * q;
    }
    final idle = m == null && !s._dragging && !s._flying && s._returnFrom == null && !s._reduce;
    final bob = idle && !s._sleeping && ((s._now / 650).floor() % 2 == 1) ? -max(2.0, cell * .5) : 0.0;
    final dx = kf.dx * s._f + s._off.dx;
    final dy = kf.dy * s._f + s._off.dy + bob;
    final rot = (kf.rot + s._lean + s._dragTilt) * pi / 180;

    // Shadow stays on the floor and shrinks as the pet lifts off.
    final lift = (-(kf.dy * s._f + s._off.dy) / max(1.0, h)).clamp(0.0, 1.0).toDouble();
    paint.color = C.shadow.withAlpha((0x55 * (1 - lift * .6)).round());
    canvas.drawOval(Rect.fromCenter(center: Offset(pivot.dx + s._off.dx, pivot.dy + 4), width: w * .62 * (1 - lift * .4), height: max(6.0, w * .075)), paint);

    final burst = s._burst;
    if (burst != null) {
      final left = pivot.dx - w / 2;
      final top = pivot.dy - h;
      for (final d in burst) {
        paint.color = d.c;
        canvas.drawRect(Rect.fromLTWH(left + d.hx * cell + d.dx, top + d.hy * cell + d.dy, cell, cell), paint);
      }
    } else {
      canvas.save();
      // Rotate around the sprite's middle (rolls and spins stay above the
      // floor), but squash and stretch from the feet.
      canvas.translate(pivot.dx + dx, pivot.dy + dy - h / 2);
      canvas.rotate(rot);
      canvas.translate(0, h / 2);
      canvas.scale(sx, sy);
      final pad = (rot != 0 || sx != 1 || sy != 1) ? .6 : 0.0; // hide seams when transformed
      canvas.translate(-w / 2, -h);
      canvas.drawPicture(s.spritePicture(cell, pad));
      canvas.restore();
    }

    for (final p in s._parts) {
      paintParticle(canvas, p, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StagePainter old) => old.s != s;
}
