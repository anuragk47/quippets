import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../core/config.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/press.dart';
import '../core/sfx.dart';
import '../core/tokens.dart';
import 'bubble_fit.dart';
import 'face.dart';
import 'moves.dart';
import '../core/widget_bridge.dart';
import 'particles.dart';
import 'scene.dart';
import 'raster.dart';
import 'reactions.dart';
import 'wear.dart';

typedef LineSource = Line Function();

/// Where the pet stands when its habitat fills the whole page (see
/// PetLayout). Without one, the stage is a panel and works it out itself.
@immutable
class StageFrame {
  /// The feet, above the bottom edge.
  final double feet;

  /// Sprite size: 16 cells across.
  final double pet;

  /// The pet's middle, from the left.
  final double centerX;

  /// Nothing the pet says goes above this.
  final double top;

  /// The floor's edge, as a fraction of the height.
  final double horizon;
  const StageFrame({required this.feet, required this.pet, required this.centerX, required this.top, required this.horizon});

  @override
  bool operator ==(Object other) =>
      other is StageFrame && other.feet == feet && other.pet == pet && other.centerX == centerX && other.top == top && other.horizon == horizon;

  @override
  int get hashCode => Object.hash(feet, pet, centerX, top, horizon);
}

/// The interactive home of one pet.
///
/// Interactions: tap = boop (move, particles, sound, line) · 5 fast taps =
/// pixel burst · rapid boops build combos · hold = petting (hearts, purr,
/// then a cheesy line) · drag = pick up, release to toss (bounces) ·
/// hover = leans towards the pointer · left alone it fidgets, then dozes
/// off; a tap wakes it. Enter/Space boop when focused.
///
/// Feelings: the face (eyes, mouth, blush) and head react to everything —
/// happy or laughing on boops (depending on what it says), love after
/// petting, scared then thrilled when picked up, dizzy after a burst or a
/// hard landing, bored and then sad when ignored. At rest it blinks and
/// glances around, and follows the pointer on desktop.
class PetStage extends StatefulWidget {
  final Pet pet;
  final String displayName;
  final LineSource nextLine;
  final LineSource cheesyLine;
  final VoidCallback onBoop;
  final double radius;

  /// Called with every line the pet says (for the share card).
  final ValueChanged<Line>? onLine;

  /// Called with what the pet last said here, for its home-screen widget: a
  /// line, or the answer once a quiz is answered. Not called for a line that
  /// came from the widget in the first place.
  final ValueChanged<Line>? onSaid;

  /// Set when the habitat is the whole page's background.
  final StageFrame? frame;

  /// Drags that start this close to the left edge don't pick up the pet
  /// (swipe back on a pet opened from All pets).
  final double edgeGuard;

  const PetStage({
    super.key,
    required this.pet,
    required this.displayName,
    required this.nextLine,
    required this.cheesyLine,
    required this.onBoop,
    this.radius = 22,
    this.onLine,
    this.onSaid,
    this.frame,
    this.edgeGuard = 0,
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
    if (_wearShown != null && _now - _wearShownT0 < 260) return 2; // putting it on
    var level = _scene.activity;
    for (final p in _parts) {
      if (p.kind != 'z') return 2;
      level = 1;
    }
    if (_sleeping) level = max(level, 1);
    if (!_reduce && !_calmMoods.contains(_shown)) return 2;
    if (_shown != Mood.neutral) level = max(level, 1);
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
  final Map<String, Still> _spriteStills = {};
  /// [part]: 'all', or 'head' / 'body' for pets whose head moves on its own.
  Still spritePicture(double cell, double pad, [String part = 'all']) {
    final key = '${widget.pet.id}|$cell|$pad|$part';
    final face = widget.pet.face;
    final size = Size(cell * widget.pet.gridW + pad, cell * widget.pet.gridH + pad);
    return _spriteStills.putIfAbsent(key, () => Still.record(size, (c) {
      final paint = Paint()..isAntiAlias = false;
      for (final px in widget.pet.cells) {
        // The body keeps the row where the head attaches, so a turning head
        // never shows a gap.
        if (part == 'body' && face != null && face.inHead(px.x, px.y) && !face.isNeckEdge(px.x, px.y)) continue;
        if (part == 'head' && face != null && !face.inHead(px.x, px.y)) continue;
        paint.color = px.color;
        c.drawRect(Rect.fromLTWH(px.x * cell, px.y * cell, cell + pad, cell + pad), paint);
      }
    }));
  }

  /// What the pet wears, recorded once per wear and size: the [head] part
  /// (hats, glasses) or the rest (a chain).
  ui.Picture wearPicture(String wear, double cell, double pad, {required bool head}) =>
      _spritePics.putIfAbsent('${widget.pet.id}|$cell|$pad|wear:$wear:$head', () => recordWear(widget.pet, wear, cell, pad, head: head));

  /// The face for a mood, recorded once per mood and size.
  ui.Picture? facePicture(String mood, double cell, double pad) {
    final face = widget.pet.face;
    if (face == null || !face.shows(mood)) return null;
    return _spritePics.putIfAbsent('${widget.pet.id}|$cell|$pad|face:$mood', () => face.record(mood, cell, pad));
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
  // Quiz: null until answered, then the option tapped, or -1 if a boop
  // revealed the answer instead.
  int? _quizPick;

  final List<double> _taps = [];
  double _lastBoop = -1e9;
  int _combo = 0;
  String? _badge;
  double _badgeT0 = -1e9;

  // ---------- feelings ----------
  // Moods with slow or no motion (don't need 60fps).
  static const _calmMoods = {Mood.neutral, Mood.blink, Mood.bored, Mood.sad, Mood.sleepy, Mood.asleep};
  String _mood = Mood.neutral; // set by events, lasts until _moodUntil
  double _moodUntil = 0;
  List<(String, double)> _moodQueue = const []; // what comes after it
  String _shown = Mood.neutral; // on the face this frame
  double _shownT0 = 0;
  double _nextBlink = 2500;
  double _blinkUntil = 0;
  double _nextLook = 7000;
  String _look = Mood.neutral;
  double _lookUntil = 0;
  double _lastTear = 0;
  double _lastSpark = 0;
  double _dragT0 = 0;
  bool _hovering = false;

  // ---------- what it wears ----------
  String? _wear; // put on for a line, until _wearUntil
  double _wearUntil = 0;
  String? _wearShown; // on the pet this frame
  double _wearShownT0 = 0;
  final Map<String, bool> _wearFits = {};

  /// Wears [wear] for [ms] (null takes off whatever it had on).
  void _putOn(String? wear, double ms) {
    if (wear != null && !(_wearFits[wear] ??= wearFits(widget.pet, wear))) wear = null;
    _wear = wear;
    _wearUntil = _now + ms;
  }

  String? _pickWear() {
    if (_burst != null) return null;
    if (_sleeping) return Wear.nightcap;
    return _now < _wearUntil ? _wear : null;
  }

  final SceneFx _scene = SceneFx();
  double _daylight = sceneDaylight();
  double _lastDaylight = 0;

  double _rr(double a, double b) => a + _rng.nextDouble() * (b - a);

  @override
  void initState() {
    super.initState();
    _faceNow.remove(widget.pet.id);
    _lineFace.remove(widget.pet.id);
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
    _show(o.$2, fromWidget: true);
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
      _mood = Mood.neutral;
      _moodUntil = 0;
      _moodQueue = const [];
      _shown = Mood.neutral;
      _wear = null;
      _wearShown = null;
      _wearFits.clear();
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
    for (final p in _spriteStills.values) {
      p.dispose();
    }
    super.dispose();
  }

  // ---------- geometry ----------
  double get _cell {
    final frame = widget.frame;
    if (frame != null) return max(3, (frame.pet / 16).floor()).toDouble();
    final s = min(_size.height * 0.42, _size.width * 0.46);
    return max(3, (s / 16).floor()).toDouble();
  }

  double get _spriteW => _cell * widget.pet.gridW;
  double get _spriteH => _cell * widget.pet.gridH;
  double get _f => _spriteW / 160; // design px -> real px
  Offset get _pivot {
    final frame = widget.frame;
    if (frame != null) return Offset(frame.centerX, _size.height - frame.feet);
    return Offset(_size.width / 2, _size.height - max(18.0, _size.height * 0.09));
  }

  /// Space kept clear at the top, and the width around the pet that its
  /// speech can use.
  double get _top => widget.frame?.top ?? 12;
  double get _roomW {
    final frame = widget.frame;
    return frame == null ? _size.width : 2 * min(frame.centerX, _size.width - frame.centerX);
  }

  Offset get _spriteTop => _pivot + _off + Offset(0, -_spriteH - 6);
  Offset get _spriteCenter => _pivot + _off + Offset(0, -_spriteH / 2);

  // ---------- loop ----------
  void _tick(Duration e) {
    final nowClock = _clock.elapsed;
    final raw = (nowClock - _lastClock).inMicroseconds / 1000.0;
    _lastClock = nowClock;
    if (raw <= 0 || _size == Size.zero) return;
    // Ambient frames are up to 100ms apart; keep time honest but cap jumps.
    final dt = min(raw, 120.0);
    _now += dt;
    final k = dt / 16.7;
    if (_now - _lastDaylight > 30000) {
      _daylight = sceneDaylight();
      _lastDaylight = _now;
    }
    _scene.step(dt, _now, _size, widget.pet.habitat, widget.frame?.horizon ?? .74, _reduce, _daylight);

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

    _stepMood();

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
    // (`?? -9`: null and 0 have the same hash in Dart, so picking the first
    // quiz answer used to look like no change and never redraw.)
    final sig = Object.hash(_line, _line == null ? 0 : (lt < 0 ? -1 : (lt < 200 ? (lt / 200 * 3).floor() : 3)), _quizPick ?? -9, _badge, _sleeping, _dragging, _size);
    if (sig != _overlaySig) {
      _overlaySig = sig;
      setState(() {});
    }
  }

  double get _minX => -(_pivot.dx - _spriteW / 2 - 8);
  double get _maxX => _size.width - _pivot.dx - _spriteW / 2 - 8;
  double get _minY => -(_pivot.dy - _spriteH - (widget.frame == null ? 8 : _top));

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
          _feel(Mood.dizzy, 1300, then: [_rng.nextDouble() < .45 ? (Mood.grumpy, 1200) : (Mood.happy, 800)]);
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

  // ---------- feelings ----------
  void _feel(String mood, double ms, {List<(String, double)> then = const []}) {
    _mood = mood;
    _moodUntil = _now + ms;
    _moodQueue = List.of(then);
  }

  /// What the face shows right now. Gestures win over moods; a resting
  /// face gets bored, then sad, and blinks and glances around meanwhile.
  /// For testing: ?mood=<name> holds that face (see tools/petfaces.py).
  static final String? _forcedMood = Uri.base.queryParameters['mood'];
  // ?quizlog=1: logs quiz buttons, taps and answers to the console (CI tests).
  static final bool _quizLog = Uri.base.queryParameters['quizlog'] == '1';
  final List<GlobalKey> _chipKeys = List.generate(4, (_) => GlobalKey());
  void _qlog(String m) {
    if (_quizLog) debugPrint('QUIZ ${_now.round()} $m');
  }

  String _pickMood() {
    if (_forcedMood != null) return _forcedMood!;
    if (_burst != null) return Mood.neutral;
    if (_sleeping) return Mood.asleep;
    if (_petting) return Mood.bliss;
    if (_dragging) return _now - _dragT0 < 450 ? Mood.scared : Mood.excited;
    if (_flying) return Mood.joy;
    while (_now >= _moodUntil && _moodQueue.isNotEmpty) {
      final n = _moodQueue.first;
      _moodQueue = _moodQueue.sublist(1);
      _mood = n.$1;
      _moodUntil = _now + n.$2;
    }
    if (_mood != Mood.neutral && _now < _moodUntil) return _mood;
    final idle = _now - _lastInteract;
    if (idle > Tuning.sleepAfterMs * .66) return Mood.sad;
    if (idle > Tuning.sleepAfterMs * .4) return Mood.bored;
    if (_now < _blinkUntil) return Mood.blink;
    if (_now >= _nextBlink) {
      _blinkUntil = _now + 140;
      // Sometimes a double blink.
      _nextBlink = _now + (_rng.nextDouble() < .2 ? 300 : _rr(2200, 5500));
      return Mood.blink;
    }
    if (_hovering && _lean.abs() > 2.5) return _lean < 0 ? Mood.lookL : Mood.lookR;
    if (_now < _lookUntil) return _look;
    if (_now >= _nextLook) {
      const looks = [Mood.lookL, Mood.lookR, Mood.lookL, Mood.lookR, Mood.lookU, Mood.curious, Mood.happy];
      _look = looks[_rng.nextInt(looks.length)];
      _lookUntil = _now + _rr(700, 1400);
      _nextLook = _now + _rr(5000, 10000);
      return _look;
    }
    return Mood.neutral;
  }

  void _stepMood() {
    final m = _pickMood();
    if (m != _shown) {
      // A blink doesn't restart the head motion it interrupts.
      if (m != Mood.blink && _shown != Mood.blink) _shownT0 = _now;
      _shown = m;
      _faceNow[widget.pet.id] = m;
    }
    final w = _pickWear();
    if (w != _wearShown) {
      _wearShown = w;
      _wearShownT0 = _now;
      if (w == null) {
        _wearNow.remove(widget.pet.id);
      } else {
        _wearNow[widget.pet.id] = w;
      }
    }
    if (_reduce || _burst != null) return;
    final face = widget.pet.face;
    if (_shown == Mood.sad && face != null && _now - _lastTear > 1100) {
      _lastTear = _now;
      final e = _spriteTop + Offset(-_spriteW / 2, 0) + face.eyeAt * _cell + Offset(0, _cell * (.6 + _headDrop));
      _parts.add(Particle(kind: 'drop', color: palettes['drop']![0], x: e.dx, y: e.dy, vx: _rr(-.3, .3), vy: .4, gravity: .09, life: 1100, size: max(2.0, _cell * .4)));
    }
    if ((_shown == Mood.excited || _shown == Mood.joy) && _now - _lastSpark > 380) {
      _lastSpark = _now;
      final top = _spriteTop;
      _parts.add(Particle(kind: _shown == Mood.joy ? 'note' : 'spark', color: palettes[_shown == Mood.joy ? 'note' : 'spark']![_rng.nextInt(3)],
          x: top.dx + _rr(-_spriteW * .6, _spriteW * .6), y: top.dy + _rr(-6, 14), vx: _rr(-.4, .4), vy: _rr(-1.4, -.8), life: 900));
    }
  }

  /// How far the face has dropped (sad, sleepy), in cells, for tears.
  double get _headDrop => max(0.0, moodMotion(_shown, _now - _shownT0).dy);

  String _moodFor(Line l) => moodFor(l, _rng);
  String? _wearFor(Line l, String mood) => wearFor(l, mood, _rng);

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

  void _show(Line l, {bool fromWidget = false}) {
    _wake();
    _line = l;
    _quizPick = null;
    // Any other line takes the riddle's place, so its answer goes too.
    _pendingAnswer = l.answer;
    widget.onLine?.call(l);
    if (!fromWidget) widget.onSaid?.call(l);
    _lineT0 = _now;
    if (l.tag == 'sound' || l.tag == 'being petted' || l.tag == 'surprise') {
      _lineDur = 1300;
    } else if (l.answer != null || l.isQuiz) {
      _lineDur = 9000;
    } else {
      _lineDur = min(6000, 1600 + 45.0 * l.text.length);
    }
  }

  void _boop() {
    final idleFor = _now - _lastInteract;
    _interact();
    widget.onBoop();
    Sfx.i.tick();

    if (_sleeping) {
      _sleeping = false;
      _start('wake');
      _scene.boop(_pivot + _off);
      Sfx.i.play('yawn', volume: .6);
      _show(Line('just woke up', catMeta[Cat.sound]!.dot, _wakeLines[_rng.nextInt(_wakeLines.length)]));
      _putOn(Wear.nightcap, 1800); // takes a moment to come off
      _feel(Mood.sleepy, 1400, then: [(Mood.blink, 140), (Mood.neutral, 120), (Mood.blink, 140), (Mood.happy, 900)]);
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
      _putOn(Wear.partyHat, 3400);
      // The face comes back after the pixels do (about 1.1s).
      _feel(Mood.dizzy, 2500, then: [(Mood.joy, 900)]);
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

    // An unanswered quiz: a boop shows the right answer, like a riddle.
    final shown = _line;
    _qlog('boop quiz=${shown?.isQuiz} pick=$_quizPick');
    if (shown != null && shown.isQuiz && _quizPick == null) {
      setState(() => _quizPick = -1);
      _saidAnswer(shown);
      _feelAfterBoop(Mood.joy, idleFor, comboHit);
      return;
    }
    final pending = _pendingAnswer;
    if (pending != null) {
      _show(Line('answer', catMeta[Cat.riddle]!.dot, pending));
      _feelAfterBoop(Mood.joy, idleFor, comboHit);
      return;
    }
    final l = widget.nextLine();
    _show(l);
    final mood = _moodFor(l);
    _putOn(comboHit ? Wear.partyHat : _wearFor(l, mood), _lineDur.clamp(2200.0, 4200.0).toDouble());
    _feelAfterBoop(mood, idleFor, comboHit);
  }

  /// An answered quiz: the widget says the answer instead of asking again.
  void _saidAnswer(Line quiz) => widget.onSaid?.call(Line('answer', quiz.dot, quiz.flatAnswer!));

  /// Tapped one of the quiz's answers.
  void _answerQuiz(int i) {
    final l = _line;
    _qlog('answer-tap i=$i quiz=${l?.isQuiz} pick=$_quizPick');
    if (l == null || !l.isQuiz || _quizPick != null) return;
    _interact();
    setState(() => _quizPick = i);
    _saidAnswer(l);
    Sfx.i.tick();
    if (i == l.correct) {
      Sfx.i.play('combo', volume: .5);
      _start(_pickMove());
      _spawn('spark', big: true);
      _scene.boop(_pivot + _off);
      _lineFace[widget.pet.id] = Mood.joy;
      _putOn(_rng.nextBool() ? Wear.gradCap : Wear.partyHat, 2600);
      _feel(Mood.excited, 900, then: [(Mood.joy, 1600)]);
    } else {
      Sfx.i.play('thud', volume: .4);
      _lineFace[widget.pet.id] = Mood.curious;
      _feel(Mood.surprised, 380, then: [(Mood.sad, 1100), (Mood.happy, 900)]);
    }
  }

  void _feelAfterBoop(String mood, double idleFor, bool comboHit) {
    _lineFace[widget.pet.id] = mood; // the share card's fallback face
    final ms = _lineDur.clamp(1800.0, 3400.0).toDouble();
    if (comboHit) {
      _feel(Mood.excited, 1600, then: [(mood, ms)]);
    } else if (idleFor > Tuning.sleepAfterMs * .66) {
      // It was sad you left. Startled, then over the moon.
      _feel(Mood.surprised, 420, then: [(Mood.joy, 1400), (mood, ms)]);
    } else if (idleFor > 8000) {
      _feel(Mood.surprised, 360, then: [(mood, ms)]);
    } else {
      _feel(mood, ms);
    }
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
    _putOn(_rng.nextDouble() < .5 ? Wear.heartShades : null, 3300);
    _feel(Mood.love, 2400, then: [(Mood.bliss, 900)]);
  }

  void _panStart(DragStartDetails d) {
    if (d.localPosition.dx < widget.edgeGuard) return;
    _interact();
    if (_reduce) return;
    _sleeping = false;
    _dragging = true;
    _dragT0 = _now;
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
      // Drawn before it first moves (while its page slides in).
      _scene.place(_size, widget.pet.habitat, widget.frame?.horizon ?? .74);
      return FocusableActionDetector(
        actions: pressActions(_boop),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        mouseCursor: _dragging ? SystemMouseCursors.grabbing : SystemMouseCursors.click,
        child: Semantics(
          button: true,
          label: 'Boop ${widget.displayName}',
          hint: 'Hold to pet, drag to toss',
          child: MouseRegion(
            onHover: (e) {
              _wake();
              _hovering = true;
              if (_size.width > 0) _leanTarget = ((e.localPosition.dx - _pivot.dx) / (_size.width / 2)).clamp(-1.0, 1.0) * 7;
            },
            onExit: (_) {
              _leanTarget = 0;
              _hovering = false;
            },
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
                  borderRadius: widget.frame == null ? BorderRadius.circular(widget.radius) : null,
                  color: hab,
                  boxShadow: widget.frame == null ? const [BoxShadow(color: C.edge, offset: Offset(0, 5))] : null,
                ),
                // Drawn on top: a border in the decoration would shrink the
                // drawing, and the scenery would jump.
                foregroundDecoration: _focused
                    ? BoxDecoration(
                        borderRadius: widget.frame == null ? BorderRadius.circular(widget.radius) : null,
                        border: Border.all(color: C.accent, width: 3),
                      )
                    : null,
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _painter))),
                    _bubble(),
                    if (_quizLog)
                      Positioned.fill(
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: (e) => _qlog('down ${e.position.dx.round()},${e.position.dy.round()} ${e.kind.name}'),
                          onPointerUp: (e) => _qlog('up ${e.position.dx.round()},${e.position.dy.round()}'),
                        ),
                      ),
                    if (_badge != null)
                      Positioned(
                        top: _top,
                        right: _size.width - _pivot.dx - _roomW / 2 + 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(8)),
                          child: Text(_badge!, style: px(13, w: 700, color: C.onAccent)),
                        ),
                      ),
                    if (_sleeping)
                      Positioned(
                        left: _pivot.dx - _roomW / 2,
                        width: _roomW,
                        // On its own page: over the sleeping pet's head.
                        bottom: widget.frame == null ? 10 : widget.frame!.feet + _spriteH + 44,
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

  // The bubble rebuilds a few times while it pops in; measure each line once.
  final Map<int, BubbleFit> _fits = {};
  Object? _needKey;
  double _need = 0;
  BubbleFit _fitFor(String text, String tag, double base, double roomW, double roomH, TextScaler scaler, List<String>? options) {
    final key = Object.hash(text, tag, base, roomW, roomH, scaler, options == null ? null : Object.hashAll(options));
    if (_fits.length > 8) _fits.clear();
    return _fits[key] ??= fitBubble(text: text, tag: tag, base: base, roomW: roomW, roomH: roomH, stageW: _roomW, scaler: scaler, options: options);
  }

  String _quizTag(Line l) {
    final p = _quizPick;
    if (p == null) return 'tap an answer';
    if (p < 0) return 'answer';
    return p == l.correct ? 'you got it!' : 'not quite';
  }

  /// The quiz's three answers. Tapping one answers; once answered they stop
  /// catching taps, so the next tap on them boops the pet like anywhere else.
  Widget _quizChips(Line l, BubbleFit fit) {
    final opts = l.options!;
    final open = _quizPick == null;
    final fs = fit.chipFs;
    if (_quizLog) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final rects = <String>[];
        for (var i = 0; i < opts.length; i++) {
          final b = _chipKeys[i].currentContext?.findRenderObject() as RenderBox?;
          if (b == null || !b.attached) continue;
          final o = b.localToGlobal(Offset.zero);
          rects.add('${o.dx.round()},${o.dy.round()},${b.size.width.round()},${b.size.height.round()}');
        }
        final stage = context.findRenderObject() as RenderBox?;
        final head = stage == null || !stage.attached ? -1 : stage.localToGlobal(Offset(0, _pivot.dy - _spriteH)).dy.round();
        _qlog('chips open=$open pick=$_quizPick correct=${l.correct} head=$head rects=${rects.join(';')}');
      });
    }
    Widget chip(int i) {
      final right = i == l.correct;
      final picked = i == _quizPick;
      var bg = C.bubble;
      var edge = C.onBubbleMute;
      var fade = 1.0;
      if (!open) {
        if (right) {
          bg = const Color(0xFF6EE7B7);
          edge = const Color(0xFF1F8A5B);
        } else if (picked) {
          bg = const Color(0xFFFF8FA3);
          edge = const Color(0xFFB0304F);
        } else {
          fade = .4;
        }
      }
      final box = Container(
        padding: EdgeInsets.symmetric(horizontal: fit.chipPadH, vertical: fit.chipPadV),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(fs * 0.45),
          border: Border.all(color: edge, width: 2),
          boxShadow: [BoxShadow(color: edge.withAlpha(70), offset: const Offset(0, 3))],
        ),
        child: Text(opts[i], textAlign: TextAlign.center, style: px(fs, w: 700, color: C.onBubble, height: 1.2)),
      );
      return Semantics(
        key: _chipKeys[i],
        container: true,
        button: true,
        enabled: open,
        label: !open && right ? '${opts[i]}, the right answer' : opts[i],
        excludeSemantics: true,
        onTap: open ? () => _answerQuiz(i) : null,
        child: Opacity(
          opacity: fade,
          child: open
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _answerQuiz(i), child: box),
                )
              : box,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: fit.chipsTop),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: fit.chipGap,
        runSpacing: fit.chipGap * 0.9,
        children: [for (var i = 0; i < opts.length; i++) chip(i)],
      ),
    );
  }

  Widget _bubble() {
    final l = _line;
    if (l == null) return const SizedBox.shrink();
    final t = _now - _lineT0;
    // The last line stays up until the next tap replaces it.
    if (t < 0) return const SizedBox.shrink();
    // Asleep on its own page, the note about waking it goes here instead.
    if (_sleeping && widget.frame != null) return const SizedBox.shrink();
    double s = 1, o = 1;
    if (t < 200) {
      final step = (t / 200 * 3).floor() / 3;
      s = .6 + .4 * step;
      o = step.clamp(.2, 1.0).toDouble();
    }
    // Base size follows the pet's sprite pixel, so bubble and pet scale
    // together: about 14px on small phones up to 22px on big windows, in
    // 2px steps (Pixelify is crisper at even sizes). Each line then starts
    // bigger the shorter it is and steps down until it fits (bubble_fit.dart).
    final base = (((11.5 + _cell * 0.5) / 2).floorToDouble() * 2).clamp(14.0, 22.0).toDouble();

    // Sit just above the pet's head (where it rests, so the bubble doesn't
    // chase hops and tosses), leaving room for a hop. Grows upwards and
    // never closer than 12px to the top; if there's barely room above the
    // pet, keep space for a few lines and let it overlap.
    // A quiz sits closer to the head (less room kept for a hop) so its
    // question and buttons fit above the pet.
    final gap = (l.isQuiz || widget.frame != null ? 14 : 32) * _f + 8;
    final headY = _pivot.dy - _spriteH;
    final minRoom = base * 6;
    var bottom = min(_size.height - headY + gap, _size.height - _top - minRoom).clamp(0.0, _size.height).toDouble();
    final tag = l.isQuiz
        ? '${l.tag} · ${_quizTag(l)}'
        : (l.answer != null && _pendingAnswer != null ? '${l.tag} · tap to answer' : l.tag);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    var fit = _fitFor(l.text, tag, base, _roomW - 24, _size.height - _top - bottom, scaler, l.options);
    if (l.isQuiz && fit.maxLines != null) {
      // Even small text doesn't fit above the head (short screens): rather
      // than cut the question or push buttons out of the bubble, come down
      // over the pet, only as far as needed.
      final needKey = Object.hash(l.text, tag, base, _size, _roomW, scaler);
      if (needKey != _needKey) {
        _needKey = needKey;
        _need = fitBubble(text: l.text, tag: tag, base: base, roomW: _roomW - 24, roomH: double.infinity, stageW: _roomW, scaler: scaler, options: l.options, maxSize: min(14.0, base)).height;
      }
      bottom = (_size.height - _top - _need - 2).clamp(0.0, bottom).toDouble();
      fit = _fitFor(l.text, tag, base, _roomW - 24, _size.height - _top - bottom, scaler, l.options);
    }
    final fs = fit.fs, tagFs = fit.tagFs, u = fit.pad;

    return Positioned(
      top: _top,
      left: _pivot.dx - _roomW / 2 + 12,
      width: _roomW - 24,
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
              label: l.isQuiz ? '$tag. ${l.text}' : '${l.tag}. ${l.text}',
              child: _MaybeExclude(
                exclude: !l.isQuiz,
                // Sizes in [fit] already include the phone's font-size setting.
                child: MediaQuery.withNoTextScaling(
                  // fitBubble measures with the bare px() style, so render
                  // with exactly that: without this reset the M3 theme's
                  // bodyMedium (letterSpacing 0.25, height 1.43) leaks in,
                  // lines wrap wider than measured and spill past the tail.
                  child: DefaultTextStyle(
                    style: const TextStyle(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Container(
                            constraints: BoxConstraints(maxWidth: fit.maxW),
                            padding: EdgeInsets.fromLTRB(u * 0.85, u * 0.45, u * 0.85, u * 0.6),
                            decoration: BoxDecoration(
                              color: C.bubble,
                              borderRadius: BorderRadius.circular(u * 0.6),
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
                                      child: ExcludeSemantics(
                                        child: Text(tag, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(tagFs, w: 700, color: C.onBubbleMute)),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: fs * 0.12),
                                ExcludeSemantics(
                                  child: Text(l.text,
                                      textAlign: TextAlign.center,
                                      maxLines: fit.maxLines,
                                      overflow: fit.maxLines == null ? null : TextOverflow.ellipsis,
                                      style: px(fs, w: 600, color: C.onBubble, height: 1.3)),
                                ),
                                if (l.isQuiz) _quizChips(l, fit),
                              ],
                            ),
                          ),
                        ),
                        // Tail pointing down at the pet.
                        CustomPaint(size: Size(u * 0.9, u * 0.5), painter: const _TailPainter(C.bubble)),
                      ],
                    ),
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

/// Leaves a quiz's answer buttons reachable by screen readers; every other
/// bubble is read out once through its live region.
class _MaybeExclude extends StatelessWidget {
  final bool exclude;
  final Widget child;
  const _MaybeExclude({required this.exclude, required this.child});

  @override
  Widget build(BuildContext context) => exclude ? ExcludeSemantics(child: child) : child;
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
    var dx = kf.dx * s._f + s._off.dx;
    var dy = kf.dy * s._f + s._off.dy + bob;
    var rotDeg = kf.rot + s._lean + s._dragTilt;

    // Feelings move the head. Pets that are all head move as a whole:
    // up is a little lift, down is a hunch.
    final face = pet.face;
    final mood = s._shown;
    var mo = s._reduce ? (dx: 0.0, dy: 0.0, rot: 0.0) : moodMotion(mood, s._now - s._shownT0);
    if (face != null && face.behind && const {Mood.scared, Mood.sad, Mood.asleep, Mood.grumpy}.contains(mood)) {
      // Turtle and snail pull their heads in.
      mo = (dx: mo.dx - 1.6 * min(1.0, (s._now - s._shownT0) / 200), dy: mo.dy, rot: 0.0);
    }
    final split = face?.head != null;
    if (!split) {
      dx += mo.dx * cell;
      if (mo.dy < 0) {
        dy += mo.dy * cell;
      } else {
        sy *= 1 - .045 * mo.dy;
        sx *= 1 + .03 * mo.dy;
      }
      rotDeg += mo.rot * .6;
    }
    final rot = rotDeg * pi / 180;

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
      final pad = (rot != 0 || sx != 1 || sy != 1 || split) ? .6 : 0.0; // hide seams when transformed
      canvas.translate(-w / 2, -h);
      final facePic = s.facePicture(mood, cell, pad);
      final wear = s._wearShown;
      // Hats and glasses come down onto the head as they're put on.
      final drop = (wear == null || s._reduce) ? 0.0 : pow(1 - min(1.0, (s._now - s._wearShownT0) / 220), 2) * -cell * 1.5;
      void wearOn({required bool head}) {
        if (wear == null) return;
        if (head && drop != 0) {
          canvas.save();
          canvas.translate(0, drop.toDouble());
          canvas.drawPicture(s.wearPicture(wear, cell, pad, head: true));
          canvas.restore();
        } else {
          canvas.drawPicture(s.wearPicture(wear, cell, pad, head: head));
        }
      }

      if (!split) {
        s.spritePicture(cell, pad).draw(canvas);
        if (facePic != null) canvas.drawPicture(facePic);
        wearOn(head: false);
        wearOn(head: true);
      } else {
        final hr = face!.head!;
        final hx = mo.dx * cell, hy = mo.dy * cell;
        void head() {
          canvas.save();
          final pv = face.neckPivot * cell;
          canvas.translate(pv.dx + hx, pv.dy + hy);
          canvas.rotate(mo.rot * .7 * pi / 180);
          canvas.translate(-pv.dx, -pv.dy);
          s.spritePicture(cell, pad, 'head').draw(canvas);
          if (facePic != null) canvas.drawPicture(facePic);
          wearOn(head: true);
          canvas.restore();
        }

        if (face.behind) head();
        s.spritePicture(cell, pad, 'body').draw(canvas);
        paintNeck(canvas, paint, pet, hr, cell, hx, hy, face.neck);
        wearOn(head: false);
        if (!face.behind) head();
      }
      canvas.restore();
    }

    for (final p in s._parts) {
      paintParticle(canvas, p, paint);
    }
    if (burst == null) _feelings(canvas, paint, mood, Offset(pivot.dx + dx, pivot.dy + dy - h), w, cell);
  }

  /// Signs beside the head ('!', '?', hearts, anger, sweat) and stars
  /// circling a dizzy pet. [top] is the top middle of the sprite.
  void _feelings(Canvas canvas, Paint paint, String mood, Offset top, double w, double cell) {
    final t = s._now - s._shownT0;
    final px = max(3.0, (cell * .55).roundToDouble());
    void shape(List<String> sh, Offset at, Color col, double size) {
      paint.color = col;
      for (var y = 0; y < sh.length; y++) {
        for (var x = 0; x < sh[y].length; x++) {
          if (sh[y][x] != 'X') continue;
          canvas.drawRect(Rect.fromLTWH((at.dx + (x - sh[y].length / 2) * size).roundToDouble(), (at.dy + (y - sh.length / 2) * size).roundToDouble(), size, size), paint);
        }
      }
    }

    if (mood == Mood.dizzy && !s._reduce) {
      for (var i = 0; i < 3; i++) {
        final a = t / 260 + i * 2 * pi / 3;
        final at = top + Offset(cos(a) * w * .34, cell * 1.2 + sin(a) * cell * 1.1);
        shape(shapes['spark']!, at, palettes['star']![i % 2], px * .8);
      }
    }
    final e = emoteFor(mood);
    if (e == null) return;
    // Signs show for a moment (the bored '...' stays).
    if (e != 'dots' && t > 1700) return;
    final sh = emoteShapes[e]!;
    // Pop in over a few pixel steps, then bob.
    final grow = s._reduce ? 1.0 : (min(1.0, t / 150) * 3).ceil() / 3;
    final bobY = s._reduce ? 0.0 : (sin(t / 220) * px * .6).roundToDouble();
    final at = top + Offset(w * .42, -px * 3 + bobY);
    final size = max(1.0, (px * grow).roundToDouble());
    // A dark outline first so the sign reads on any backdrop.
    for (final o in const [Offset(-1, 0), Offset(1, 0), Offset(0, -1), Offset(0, 1)]) {
      shape(sh, at + o * size * .5, const Color(0xFF1E1830), size);
    }
    shape(sh, at, emoteColors[e]!, size);
  }

  @override
  bool shouldRepaint(covariant _StagePainter old) => old.s != s;
}

/// Stretches the head's edge across the gap when it moves away from the
/// body, so it reads as a neck (giraffe, duck, snowman...).
void paintNeck(Canvas canvas, Paint paint, Pet pet, Rect hr, double cell, double hx, double hy, String side) {
  final down = side == 'down' && hy < 0;
  final left = side == 'left' && hx > 0;
  final right = side == 'right' && hx < 0;
  if (!down && !left && !right) return;
  for (final c in pet.cells) {
    paint.color = c.color;
    if (down && c.y == hr.bottom - 1 && c.x >= hr.left && c.x < hr.right) {
      canvas.drawRect(Rect.fromLTWH(c.x * cell + hx, hr.bottom * cell + hy, cell + .6, -hy + .6), paint);
    } else if (left && c.x == hr.left && c.y >= hr.top && c.y < hr.bottom) {
      canvas.drawRect(Rect.fromLTWH(hr.left * cell, c.y * cell + hy, hx + .6, cell + .6), paint);
    } else if (right && c.x == hr.right - 1 && c.y >= hr.top && c.y < hr.bottom) {
      canvas.drawRect(Rect.fromLTWH(hr.right * cell + hx, c.y * cell + hy, -hx + .6, cell + .6), paint);
    }
  }
}

// ---------- the pet as it looks right now, for the share card ----------

/// The face each pet is showing (pet id → mood), and the feeling that went
/// with its last line. Kept up to date by the pet stage.
final Map<String, String> _faceNow = {};
final Map<String, String> _lineFace = {};
final Map<String, String> _wearNow = {};

/// What the pet has on right now (a hat, shades...), for the share card.
String? shareWearOf(String petId) => _wearNow[petId];

/// The face to put on a share card: what the pet shows right now when
/// that's a real feeling, else the reaction to the line it just said
/// (a blink or a glance shouldn't be what gets shared).
String shareMoodOf(String petId) {
  const passing = {Mood.neutral, Mood.blink, Mood.lookL, Mood.lookR, Mood.lookU};
  final now = _faceNow[petId];
  if (now != null && !passing.contains(now)) return now;
  return _lineFace[petId] ?? Mood.neutral;
}

/// Draws [pet] with the face, head pose and sign for [mood], standing with
/// its feet at [feet]. A still pose (the head settled where the mood puts
/// it), used for the share card. [upright] keeps the head where it is in the
/// sprite (the personality sheet, where accessories are drawn on top).
void paintPetPose(Canvas c, Pet pet, double cell, Offset feet, String mood, {bool upright = false, String? wear, bool signs = true}) {
  final w = cell * pet.gridW, h = cell * pet.gridH;
  final face = pet.face;
  final paint = Paint()..isAntiAlias = false;
  var mo = upright ? (dx: 0.0, dy: 0.0, rot: 0.0) : moodMotion(mood, 600);
  if (!upright && face != null && face.behind && const {Mood.scared, Mood.sad, Mood.asleep, Mood.grumpy}.contains(mood)) {
    mo = (dx: mo.dx - 1.6, dy: mo.dy, rot: 0.0);
  }
  final split = face?.head != null;
  var dx = 0.0, dy = 0.0, sx = 1.0, sy = 1.0, rot = 0.0;
  if (!split) {
    dx = mo.dx * cell;
    if (mo.dy < 0) {
      dy = mo.dy * cell;
    } else {
      sy = 1 - .045 * mo.dy;
      sx = 1 + .03 * mo.dy;
    }
    rot = mo.rot * .6 * pi / 180;
  }
  const pad = .6;
  void sprite(String part) {
    for (final px in pet.cells) {
      if (part == 'body' && face != null && face.inHead(px.x, px.y) && !face.isNeckEdge(px.x, px.y)) continue;
      if (part == 'head' && face != null && !face.inHead(px.x, px.y)) continue;
      paint.color = px.color;
      c.drawRect(Rect.fromLTWH(px.x * cell, px.y * cell, cell + pad, cell + pad), paint);
    }
  }

  final facePic = (face != null && face.shows(mood)) ? face.record(mood, cell, pad) : null;
  void wearOn({required bool head}) {
    if (wear == null) return;
    final pic = recordWear(pet, wear, cell, pad, head: head);
    c.drawPicture(pic);
    pic.dispose();
  }

  c.save();
  c.translate(feet.dx + dx, feet.dy + dy - h / 2);
  c.rotate(rot);
  c.translate(0, h / 2);
  c.scale(sx, sy);
  c.translate(-w / 2, -h);
  if (!split) {
    sprite('all');
    if (facePic != null) c.drawPicture(facePic);
    wearOn(head: false);
    wearOn(head: true);
  } else {
    final hr = face!.head!;
    final hx = mo.dx * cell, hy = mo.dy * cell;
    void head() {
      c.save();
      final pv = face.neckPivot * cell;
      c.translate(pv.dx + hx, pv.dy + hy);
      c.rotate(mo.rot * .7 * pi / 180);
      c.translate(-pv.dx, -pv.dy);
      sprite('head');
      if (facePic != null) c.drawPicture(facePic);
      wearOn(head: true);
      c.restore();
    }

    if (face.behind) head();
    sprite('body');
    paintNeck(c, paint, pet, hr, cell, hx, hy, face.neck);
    wearOn(head: false);
    if (!face.behind) head();
  }
  c.restore();
  facePic?.dispose();

  // The sign beside the head (! ? heart ...), and stars for a dizzy pet.
  if (!signs) return;
  final top = Offset(feet.dx + dx, feet.dy + dy - h);
  final px = max(3.0, (cell * .55).roundToDouble());
  void shape(List<String> sh, Offset at, Color col, double size) {
    paint.color = col;
    for (var y = 0; y < sh.length; y++) {
      for (var x = 0; x < sh[y].length; x++) {
        if (sh[y][x] != 'X') continue;
        c.drawRect(Rect.fromLTWH((at.dx + (x - sh[y].length / 2) * size).roundToDouble(), (at.dy + (y - sh.length / 2) * size).roundToDouble(), size, size), paint);
      }
    }
  }

  if (mood == Mood.dizzy) {
    for (var i = 0; i < 3; i++) {
      final a = -pi / 2 + i * 2 * pi / 3;
      shape(shapes['spark']!, top + Offset(cos(a) * w * .34, cell * 1.2 + sin(a) * cell * 1.1), palettes['star']![i % 2], px * .8);
    }
  }
  final e = emoteFor(mood);
  if (e == null) return;
  final sh = emoteShapes[e]!;
  final at = top + Offset(w * .42, -px * 3);
  for (final o in const [Offset(-1, 0), Offset(1, 0), Offset(0, -1), Offset(0, 1)]) {
    shape(sh, at + o * px * .5, const Color(0xFF1E1830), px);
  }
  shape(sh, at, emoteColors[e]!, px);
}
