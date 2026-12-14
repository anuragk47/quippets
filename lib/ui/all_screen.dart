import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../core/sfx.dart';
import '../core/tokens.dart';
import '../stage/moves.dart';
import '../stage/particles.dart';
import 'kit.dart';

/// All pets: filters (a seasonal tab like Christmas sits right after Mine), grid.
class AllScreen extends StatefulWidget {
  final ValueChanged<String> onOpen;
  final bool wide;
  const AllScreen({super.key, required this.onOpen, this.wide = false});

  @override
  State<AllScreen> createState() => _AllScreenState();
}

class _AllScreenState extends State<AllScreen> with SingleTickerProviderStateMixin {
  String _filter = 'all';
  // One page per tab, so the grid can be swiped between tabs.
  PageController? _pages;
  String? _goingTo; // set while a tab tap animates across several pages
  final Map<String, int> _moveSeq = {};
  final Map<String, String> _moveName = {};
  final Map<String, int> _saySeq = {};
  final Map<String, String> _say = {};
  final Set<String> _hidden = {};
  final Map<String, GlobalKey> _spriteKeys = {};
  final List<Timer> _timers = [];
  final GlobalKey _fxKey = GlobalKey();
  final List<Particle> _parts = [];
  final List<_Boom> _booms = [];
  final ValueNotifier<int> _frame = ValueNotifier(0);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final _rng = Random();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _ticker.dispose();
    _frame.dispose();
    _pages?.dispose();
    super.dispose();
  }

  // Neighbouring pages are built while swiping and can show the same pet,
  // so sprite keys are per tab. Effects always target the current tab.
  GlobalKey _spriteKey(String id, [String? filter]) =>
      _spriteKeys.putIfAbsent('${filter ?? _filter}|$id', () => GlobalKey());

  void _selectTab(List<(String, String)> tabs, String key) {
    final i = tabs.indexWhere((t) => t.$1 == key);
    if (i < 0 || key == _filter) return;
    setState(() {
      _filter = key;
      _goingTo = key;
    });
    final c = _pages;
    if (c == null || !c.hasClients) return;
    if (MediaQuery.of(context).disableAnimations) {
      c.jumpToPage(i);
      _goingTo = null;
    } else {
      c.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic).whenComplete(() {
        if (mounted && _goingTo == key) _goingTo = null;
      });
    }
  }

  void _onPageChanged(List<(String, String)> tabs, int i) {
    if (_goingTo != null) return; // a tab tap is animating; it has already set the tab
    if (i < tabs.length && tabs[i].$1 != _filter) setState(() => _filter = tabs[i].$1);
  }

  /// The sprite's rect in the effects layer's coordinates.
  Rect? _spriteRect(String id) {
    final sb = _spriteKey(id).currentContext?.findRenderObject() as RenderBox?;
    final fb = _fxKey.currentContext?.findRenderObject() as RenderBox?;
    if (sb == null || fb == null || !sb.attached || !fb.attached) return null;
    final tl = fb.globalToLocal(sb.localToGlobal(Offset.zero));
    return tl & sb.size;
  }

  void _kick() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration now) {
    final ms = _last == Duration.zero ? 16.7 : (now - _last).inMicroseconds / 1000;
    _last = now;
    final k = min(3.0, ms / 16.7);
    for (final p in _parts) {
      p.step(ms, k);
    }
    _parts.removeWhere((p) => !p.alive);
    final t = DateTime.now().millisecondsSinceEpoch;
    for (final b in List.of(_booms)) {
      final el = t - b.t0;
      if (el > 1150) {
        _booms.remove(b);
        if (mounted) {
          setState(() {
            _hidden.remove(b.pet.id);
            _play(b.pet.id, 'squash');
          });
        }
        continue;
      }
      b.step(el.toDouble(), k);
    }
    _frame.value++;
    if (_parts.isEmpty && _booms.isEmpty) _ticker.stop();
  }

  void _play(String id, String move) {
    _moveName[id] = move;
    _moveSeq[id] = (_moveSeq[id] ?? 0) + 1;
  }

  void _burst(Pet p) {
    final r = _spriteRect(p.id);
    if (r == null) return;
    final top = Offset(r.center.dx, r.top + 8);
    if (p.particles == 'snow') {
      final ps = spawn('snow', top, r.center, Size(r.width + 40, r.height), rng: _rng);
      for (final q in ps) {
        q.x += r.left - 20;
        q.y += r.top - 10;
      }
      _parts.addAll(ps);
    } else {
      _parts.addAll(spawn(p.particles, top, r.center, r.size, rng: _rng));
    }
    _kick();
  }

  void _explode(Pet p) {
    final r = _spriteRect(p.id);
    if (r == null) return;
    _booms.add(_Boom(p, r, DateTime.now().millisecondsSinceEpoch, _rng));
    _hidden.add(p.id);
    _kick();
  }

  /// The web prototype's wake: every pet on screen, 110ms apart, does its
  /// signature move with its particles and sound, and says its sound line.
  void _wakeAll(List<Pet> pets) {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    final reduce = MediaQuery.of(context).disableAnimations;
    for (var i = 0; i < pets.length; i++) {
      final p = pets[i];
      _timers.add(Timer(Duration(milliseconds: i * 110), () {
        if (!mounted || _hidden.contains(p.id)) return;
        setState(() {
          if (!reduce) {
            if (p.signature == 'teleport') {
              _explode(p);
            } else {
              _play(p.id, p.signature);
            }
            _burst(p);
          }
          _say[p.id] = p.soundLine;
          _saySeq[p.id] = (_saySeq[p.id] ?? 0) + 1;
        });
        Sfx.i.play(p.sound);
        final seq = _saySeq[p.id];
        _timers.add(Timer(const Duration(milliseconds: 1750), () {
          if (!mounted || _saySeq[p.id] != seq) return;
          setState(() => _say.remove(p.id));
        }));
      }));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Pp.state,
      builder: (context, _) {
        final now = DateTime.now();
        final s = Pp.state;
        final mine = s.adopted.toSet();
        final visible = Pp.reg.visible(now, mine);
        final habTabs = habitatTabs(visible, now);
        final tabs = [('all', 'Everyone'), ('mine', 'Mine'), ...habTabs];
        if (!tabs.any((t) => t.$1 == _filter)) _filter = 'all';
        _pages ??= PageController(initialPage: tabs.indexWhere((t) => t.$1 == _filter));
        List<Pet> petsFor(String f) => visible.where((p) {
              if (f == 'all') return true;
              if (f == 'mine') return mine.contains(p.id);
              return p.habitat == f;
            }).toList();
        final list = petsFor(_filter);
        final pad = widget.wide ? 32.0 : 20.0;

        // Title row and tabs stay put; only the grid scrolls.
        final header = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 8, pad, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('All pets', style: pageTitleStyle()),
                    const SizedBox(height: 2),
                    Text('${mine.length} of 3 adopted', style: px(14, color: C.mute)),
                  ]),
                ),
                Semantics(
                  button: true,
                  child: Material(
                    color: C.accent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => _wakeAll(list),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        child: Text('Wake everyone', style: px(14, w: 700, color: C.onAccent)),
                      ),
                    ),
                  ),
                ),
              ]),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 16, pad, 0),
            child: PxTabs(
                tabs: tabs,
                selected: _filter,
                onSelect: (k) => _selectTab(tabs, k),
              ),
          ),
        ]);
        Widget grid(String f) {
          final list = petsFor(f);
          return CustomScrollView(key: PageStorageKey('all-$f'), clipBehavior: Clip.none, slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 14)),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 132,
                  mainAxisExtent: 116,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, i) => PetCard(
                    pet: list[i],
                    mine: mine.contains(list[i].id),
                    onTap: () => widget.onOpen(list[i].id),
                    hopSeq: _moveSeq[list[i].id] ?? 0,
                    move: _moveName[list[i].id],
                    spriteKey: _spriteKey(list[i].id, f),
                    hideSprite: _hidden.contains(list[i].id),
                    say: _say[list[i].id],
                    saySeq: _saySeq[list[i].id] ?? 0,
                  ),
                  childCount: list.length,
                ),
              ),
            ),
            if (list.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('No pets here yet.', textAlign: TextAlign.center, style: px(15, color: C.mute)),
                ),
              ),
          ]);
        }

        return Stack(children: [
          Positioned.fill(
            child: Column(children: [
              header,
              Expanded(
                child: ClipRect(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (i) => _onPageChanged(tabs, i),
                    children: [for (final (f, _) in tabs) grid(f)],
                  ),
                ),
              ),
            ]),
          ),
          Positioned.fill(
            child: IgnorePointer(
              // Own layer: particles repaint 60fps without repainting the grid.
              child: RepaintBoundary(child: ClipRect(child: CustomPaint(key: _fxKey, painter: _FxPainter(_parts, _booms, _frame)))),
            ),
          ),
        ]);
      },
    );
  }
}

/// A pet bursting into its pixels and snapping back together (teleport).
class _Boom {
  final Pet pet;
  final Rect rect;
  final int t0;
  final List<_Px> px = [];
  _Boom(this.pet, this.rect, this.t0, Random r) {
    double rr(double a, double b) => a + r.nextDouble() * (b - a);
    final cx = pet.gridW / 2 - .5, cy = pet.gridH / 2 - .5;
    for (final c in pet.cells) {
      px.add(_Px(c.x.toDouble(), c.y.toDouble(), c.color, (c.x - cx) * rr(.3, .9) + rr(-2, 2), (c.y - cy) * rr(.3, .9) - rr(3, 7)));
    }
  }

  void step(double t, double k) {
    for (final d in px) {
      if (t < 520) {
        d.vy += .32 * k;
        d.vx *= pow(.985, k).toDouble();
        d.dx += d.vx * k;
        d.dy += d.vy * k;
        d.ox = d.dx;
        d.oy = d.dy;
      } else {
        final u = min(1.0, (t - 520) / 560);
        final e = 1 - pow(1 - u, 3).toDouble();
        d.dx = d.ox * (1 - e);
        d.dy = d.oy * (1 - e);
      }
    }
  }
}

class _Px {
  final double hx, hy;
  final Color c;
  double vx, vy, dx = 0, dy = 0, ox = 0, oy = 0;
  _Px(this.hx, this.hy, this.c, this.vx, this.vy);
}

class _FxPainter extends CustomPainter {
  final List<Particle> parts;
  final List<_Boom> booms;
  _FxPainter(this.parts, this.booms, Listenable repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    for (final p in parts) {
      paintParticle(canvas, p, paint);
    }
    for (final b in booms) {
      final cell = (b.rect.width / b.pet.gridW).floorToDouble().clamp(1.0, 100.0).toDouble();
      final ox = b.rect.left + ((b.rect.width - cell * b.pet.gridW) / 2).roundToDouble();
      final oy = b.rect.top + ((b.rect.height - cell * b.pet.gridH) / 2).roundToDouble();
      for (final d in b.px) {
        paint.color = d.c;
        canvas.drawRect(Rect.fromLTWH(ox + d.hx * cell + d.dx, oy + d.hy * cell + d.dy, cell, cell), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FxPainter old) => true;
}

class _Showcase extends StatelessWidget {
  final PetCollection collection;
  final ValueChanged<String> onOpen;
  const _Showcase({required this.collection, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final pets = collection.petIds.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
    final mine = Pp.state.adopted.toSet();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 0, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2350),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.accent.withAlpha(90), width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Row(children: [
            Expanded(
              child: Text(collection.name, style: px(22, w: 700)),
            ),
            if (collection.badge != null) collectionTag(collection.badge!, bg: collection.color, icon: collection.icon, size: 12),
          ]),
        ),
        if (collection.blurb.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 16),
            child: Text(collection.blurb, style: px(14, color: C.mute, height: 1.35)),
          ),
        const SizedBox(height: 12),
        SizedBox(
          height: 116,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 16),
            itemCount: pets.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => SizedBox(
              width: 112,
              child: PetCard(pet: pets[i], mine: mine.contains(pets[i].id), onTap: () => onOpen(pets[i].id), hideBadge: true),
            ),
          ),
        ),
      ]),
    );
  }
}

class PetCard extends StatelessWidget {
  final Pet pet;
  final bool mine;
  final VoidCallback onTap;
  final bool hideBadge;
  final bool showMineTag;
  final int hopSeq; // bump to make the pet hop
  final String? chat; // short bubble over the tile
  final String? move; // named move to play on hopSeq (default: a hop)
  final GlobalKey? spriteKey;
  final bool hideSprite;
  final String? say; // big prototype-style speech bubble
  final int saySeq;
  const PetCard({
    super.key,
    required this.pet,
    required this.mine,
    required this.onTap,
    this.hideBadge = false,
    this.showMineTag = true,
    this.hopSeq = 0,
    this.chat,
    this.move,
    this.spriteKey,
    this.hideSprite = false,
    this.say,
    this.saySeq = 0,
  });

  @override
  Widget build(BuildContext context) {
    final badge = hideBadge ? null : Pp.reg.badgeFor(pet, DateTime.now());
    final badgeCol = hideBadge ? null : Pp.reg.badgeCollection(pet, DateTime.now());
    final name = Pp.state.nameOf(pet.id, pet.name);
    return Semantics(
      button: true,
      label: '$name, ${mine ? 'adopted' : 'not adopted'}',
      child: Pressable(
        onTap: onTap,
        radius: 14,
        padding: EdgeInsets.zero,
        color: C.surface,
        border: mine ? Border.all(color: C.accent, width: 2) : null,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(children: [
                const Expanded(flex: 68, child: SizedBox.expand()),
                Expanded(flex: 32, child: Container(color: habitatColor(pet.habitat))),
              ]),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                _hop(KeyedSubtree(key: spriteKey, child: Opacity(opacity: hideSprite ? 0 : 1, child: PetSprite(pet, size: 64)))),
                const SizedBox(height: 4),
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(13)),
              ]),
            ),
          ),
          if (mine && showMineTag && chat == null && say == null)
            Positioned(top: 6, right: 6, child: _tag('Mine')),
          if (!mine && badge != null && chat == null && say == null)
            Positioned(
              top: 6,
              right: 6,
              child: badge == 'New' ? _tag(badge, bg: C.sky) : _tag(badge, bg: badgeCol?.color, icon: badgeCol?.icon),
            ),
          if (chat != null)
            Positioned(
              top: 5,
              left: 4,
              right: 4,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: C.bubble, borderRadius: BorderRadius.circular(7), boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 2))]),
                  child: Text(chat!, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(12, w: 600, color: C.onBubble)),
                ),
              ),
            ),
          if (say != null)
            Positioned(
              left: -70,
              right: -70,
              top: 34,
              child: IgnorePointer(
                child: FractionalTranslation(
                  translation: const Offset(0, -1),
                  child: Center(child: _SayBubble(key: ValueKey(saySeq), text: say!)),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  /// A quick hop with a squash on landing, replayed whenever hopSeq changes.
  Widget _hop(Widget child) {
    if (hopSeq == 0) return child;
    if (move != null) {
      final m = moveNamed(move!);
      return TweenAnimationBuilder<double>(
        key: ValueKey('$move$hopSeq'),
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: m.ms),
        child: child,
        builder: (context, t, c) {
          // Same px values as the prototype's 80px sprites, scaled to 64px,
          // pivoting at the feet like its transform-origin: 50% 100%.
          const s = .8;
          final k = m.at(t);
          var sx = k.sx * cos(k.flip * pi / 180);
          if (sx.abs() < .02) sx = .02;
          return Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.translationValues(k.dx * s, k.dy * s, 0)
              ..multiply(Matrix4.rotationZ(k.rot * pi / 180))
              ..multiply(Matrix4.diagonal3Values(sx, k.sy, 1)),
            child: c,
          );
        },
      );
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(hopSeq),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      child: child,
      builder: (context, t, c) {
        final lift = t < .7 ? sin(t / .7 * pi) * 16 : 0.0;
        final squash = t >= .7 ? sin((t - .7) / .3 * pi) * .14 : 0.0;
        return Transform.translate(
          offset: Offset(0, -lift),
          child: Transform.scale(scaleX: 1 + squash, scaleY: 1 - squash, alignment: Alignment.bottomCenter, child: c),
        );
      },
    );
  }

  Widget _tag(String t, {Color? bg, String? icon}) => collectionTag(t, bg: bg, icon: icon, size: 11);
}

/// The prototype's speech bubble: pops in over 0.2s in three steps, holds
/// 1.3s, then steps up and fades over 0.35s.
class _SayBubble extends StatelessWidget {
  final String text;
  const _SayBubble({super.key, required this.text});

  static double _steps(double v) => (v * 3).floorToDouble() / 3;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1650),
      duration: const Duration(milliseconds: 1650),
      builder: (context, ms, child) {
        double o = 1, dy = 0, sc = 1;
        if (ms < 200) {
          final p = _steps(ms / 200);
          o = p;
          dy = 6 * (1 - p);
          sc = .6 + .4 * p;
        } else if (ms > 1300) {
          final p = _steps(((ms - 1300) / 350).clamp(0.0, 1.0));
          o = 1 - p;
          dy = -6 * p;
        }
        return Opacity(
          opacity: o.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, dy), child: Transform.scale(scale: sc, alignment: Alignment.bottomCenter, child: child)),
        );
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 230),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(10, 5, 10, 6),
            decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(8), boxShadow: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 4))]),
            child: Text(text, textAlign: TextAlign.center, style: px(14, w: 600, color: const Color(0xFF1A1430), height: 1.3)),
          ),
          CustomPaint(size: const Size(14, 6), painter: _TailPainter()),
        ]),
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = C.ink);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A small pill: yellow by default ("Mine"), or a collection's own colour
/// with cream text and an optional pixel icon ("Limited").
Widget collectionTag(String t, {Color? bg, String? icon, double size = 11}) {
  final fg = bg == null ? C.onAccent : (bg == C.sky ? const Color(0xFF10213A) : const Color(0xFFFFF3DC));
  return Container(
    padding: EdgeInsets.symmetric(horizontal: size > 11 ? 8 : 6, vertical: size > 11 ? 3 : 2),
    decoration: BoxDecoration(color: bg ?? C.accent, borderRadius: BorderRadius.circular(size > 11 ? 8 : 6)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[
        PxIcon(icon, size: size - 2, color: fg),
        const SizedBox(width: 4),
      ],
      Text(t, style: px(size, w: 700, color: fg)),
    ]),
  );
}

/// Habitat filter tabs. A habitat whose pets all belong to an active showcase
/// collection (Snow during Christmas) is shown under that collection's name
/// and moved to the front.
List<(String, String)> habitatTabs(Iterable<Pet> pets, DateTime now) {
  final seasonal = <(String, String)>[];
  final rest = <(String, String)>[];
  final shows = Pp.reg.activeShowcases(now);
  for (final h in habitats.keys) {
    final inHab = pets.where((p) => p.habitat == h).toList();
    if (inHab.isEmpty) continue;
    final c = shows.where((c) => inHab.every((p) => c.petIds.contains(p.id))).firstOrNull;
    if (c != null) {
      seasonal.add((h, c.name.split(' ').first));
    } else {
      rest.add((h, habitats[h]!));
    }
  }
  return [...seasonal, ...rest];
}
