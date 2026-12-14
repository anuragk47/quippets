import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/app.dart';
import '../core/config.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/sfx.dart';
import '../core/state.dart';
import '../core/tokens.dart';
import '../core/widget_bridge.dart';
import '../core/widget_sync.dart';
import '../stage/scene.dart';
import 'all_screen.dart';
import 'kit.dart';
import 'share_card.dart';

/// Step 1: pick up to 3 pets.
class PickScreen extends StatefulWidget {
  const PickScreen({super.key});

  @override
  State<PickScreen> createState() => _PickScreenState();
}

/// Shared goodbyes, mixed in with each pet's own (see `Pet.byes`).
const _byeLines = ['Fine. I\'ll nap.', 'Oh. Okay then.', 'I\'ll be right here...', 'Your loss! Kidding. Mostly.', 'No worries. Another time!', 'Sniff. That\'s fine.'];

class _PickScreenState extends State<PickScreen> {
  final List<String> _picked = [];
  String _filter = 'all';
  final _rng = Random();
  final Map<String, String> _lastLine = {}; // pet id + kind -> last line, so it never says the same thing twice in a row

  /// A line from [options], never the one this pet just said for [kind].
  String _fresh(Pet p, String kind, List<String> options) {
    if (options.isEmpty) return p.soundLine;
    final key = '$kind:${p.id}';
    final pool = options.length > 1 ? options.where((l) => l != _lastLine[key]).toList() : options;
    final line = pool[_rng.nextInt(pool.length)];
    _lastLine[key] = line;
    return line;
  }

  // Pick reactions: who's talking in the speech strip, and what.
  Pet? _sayPet;
  String? _sayText;
  int _saySeq = 0;
  Timer? _sayTimer;
  int _sayAlign = 0; // -1 = tile near the left edge, 0 = middle, 1 = right
  final Map<String, LayerLink> _links = {};
  final Map<String, GlobalKey> _keys = {};
  LayerLink _link(String id) => _links.putIfAbsent(id, LayerLink.new);
  GlobalKey _key(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  // Every tile hops when its counter goes up; ambient chatter bubbles.
  final Map<String, int> _hops = {};
  final Map<String, String> _chat = {};
  Timer? _ambient;
  List<Pet> _shown = const [];

  @override
  void initState() {
    super.initState();
    _ambient = Timer.periodic(const Duration(milliseconds: 2400), (_) => _chatter());
    // Arrived from a shared picture: that pet is already picked and says hello.
    final shared = takeSharedPet();
    if (shared != null) {
      _picked.add(shared.id);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _say(shared, _fresh(shared, 'hello', shared.hellos));
      });
    }
  }

  @override
  void dispose() {
    _ambient?.cancel();
    _sayTimer?.cancel();
    super.dispose();
  }

  bool _reduce = false; // set in build from the system setting

  /// A random unpicked pet on screen hops and says one of its sounds.
  void _chatter() {
    if (!mounted) return;
    final options = _shown.where((p) => !_picked.contains(p.id) && !_chat.containsKey(p.id)).toList();
    if (options.isEmpty) return;
    final p = options[_rng.nextInt(options.length)];
    setState(() {
      _chat[p.id] = p.sounds[_rng.nextInt(p.sounds.length)];
      if (!_reduce) _hops[p.id] = (_hops[p.id] ?? 0) + 1;
    });
    Timer(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _chat.remove(p.id));
    });
  }

  void _say(Pet p, String text) {
    _sayTimer?.cancel();
    final box = _key(p.id).currentContext?.findRenderObject() as RenderBox?;
    final w = MediaQuery.of(context).size.width;
    if (box != null && box.hasSize) {
      final cx = box.localToGlobal(box.size.center(Offset.zero)).dx;
      _sayAlign = cx < 150 ? -1 : (cx > w - 150 ? 1 : 0);
    }
    setState(() {
      _sayPet = p;
      _sayText = text;
      _saySeq++;
      if (!_reduce) _hops[p.id] = (_hops[p.id] ?? 0) + 1;
    });
    _sayTimer = Timer(Duration(milliseconds: 1800 + 45 * text.length), () {
      if (mounted) setState(() => _sayPet = null);
    });
  }

  void _toggle(Pet p) {
    if (_picked.contains(p.id)) {
      setState(() => _picked.remove(p.id));
      // Mostly the pet's own goodbyes, sometimes a shared one.
      final own = p.byes.isNotEmpty && _rng.nextDouble() < 0.75;
      _say(p, _fresh(p, 'bye', own ? p.byes : _byeLines));
      return;
    }
    if (_picked.length >= AppState.maxPets) {
      toast(context, 'You can adopt 3 pets. Tap one of yours to swap it out.');
      return;
    }
    setState(() {
      _picked.add(p.id);
      _chat.remove(p.id);
    });
    Sfx.i.play(p.sound);
    Sfx.i.tick();
    _say(p, _fresh(p, 'hello', p.hellos));
  }

  /// The picked pet's line, floating just above its tile.
  Widget _bubble() {
    final p = _sayPet!;
    final target = _sayAlign < 0 ? Alignment.topLeft : (_sayAlign > 0 ? Alignment.topRight : Alignment.topCenter);
    final follower = _sayAlign < 0 ? Alignment.bottomLeft : (_sayAlign > 0 ? Alignment.bottomRight : Alignment.bottomCenter);
    final tailAlign = _sayAlign < 0 ? const Alignment(-.55, 0) : (_sayAlign > 0 ? const Alignment(.55, 0) : Alignment.center);
    return CompositedTransformFollower(
      key: ValueKey(_saySeq),
      link: _link(p.id),
      showWhenUnlinked: false,
      targetAnchor: target,
      followerAnchor: follower,
      offset: Offset(_sayAlign * -2.0, 2),
      child: IgnorePointer(
        child: Semantics(
          liveRegion: true,
          label: '${p.name} says: $_sayText',
          child: ExcludeSemantics(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .6, end: 1),
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              builder: (context, s, c) => Transform.scale(scale: s, alignment: Alignment(tailAlign.x, 1), child: c),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 230),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 7, 12, 9),
                    decoration: BoxDecoration(
                      color: C.bubble,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 4))],
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: px(11, w: 700, color: C.onBubbleMute)),
                      Text(_sayText ?? '', style: px(15, w: 600, color: C.onBubble, height: 1.3)),
                    ]),
                  ),
                  Align(alignment: tailAlign, child: CustomPaint(size: const Size(14, 8), painter: _Tail())),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final pets = Pp.reg.visible(now, const <String>{});
    final habTabs = habitatTabs(pets, now);
    final list = pets.where((p) => _filter == 'all' || p.habitat == _filter).toList();
    _shown = list;
    _reduce = MediaQuery.of(context).disableAnimations;
    final n = _picked.length;
    final wide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      body: Stack(children: [
        SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: CustomScrollView(slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Step 1 of 2', style: px(13, color: C.mute)),
                        const SizedBox(height: 6),
                        Text('Pick your pets', style: titleStyle(wide ? 48 : 36)),
                        const SizedBox(height: 8),
                        Text('Choose up to 3 to adopt. You can still meet the rest any time.', style: px(15, color: C.mute, height: 1.4)),
                      ]),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    sliver: SliverToBoxAdapter(
                      child: PxTabs(
                        tabs: [('all', 'Everyone'), ...habTabs],
                        selected: _filter,
                        onSelect: (k) => setState(() => _filter = k),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 124, mainAxisExtent: 116, crossAxisSpacing: 10, mainAxisSpacing: 10),
                      delegate: SliverChildBuilderDelegate((context, i) {
                        final p = list[i];
                        final idx = _picked.indexOf(p.id);
                        final dim = n >= AppState.maxPets && idx < 0;
                        return CompositedTransformTarget(
                          link: _link(p.id),
                          child: KeyedSubtree(
                            key: _key(p.id),
                            child: Opacity(
                          opacity: dim ? .45 : 1,
                          child: Stack(children: [
                            Positioned.fill(child: PetCard(pet: p, mine: idx >= 0, onTap: () => _toggle(p), hideBadge: idx >= 0, showMineTag: false, hopSeq: _hops[p.id] ?? 0, chat: _chat[p.id])),
                            if (idx >= 0)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(6)),
                                  child: Text('${idx + 1}', style: px(13, w: 700, color: C.onAccent)),
                                ),
                              ),
                          ]),
                        ),
                          ),
                        );
                      }, childCount: list.length),
                    ),
                  ),
                ]),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                decoration: const BoxDecoration(color: C.bar, border: Border(top: BorderSide(color: C.raised))),
                child: Row(children: [
                  for (var i = 0; i < AppState.maxPets; i++) ...[
                    Container(
                      width: 44,
                      height: 44,
                      margin: const EdgeInsets.only(right: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: C.raised,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: i < n ? C.accent : C.line, width: 2),
                      ),
                      child: i < n ? PetSprite(Pp.reg.byId(_picked[i])!, size: 32) : null,
                    ),
                  ],
                  const SizedBox(width: 6),
                  Expanded(
                    child: PrimaryButton(
                      n == 0 ? 'Pick a pet' : 'Adopt $n pet${n > 1 ? 's' : ''}',
                      height: 52,
                      onTap: n == 0 ? null : () => Pp.state.finishPick(List.of(_picked)),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
        if (_sayPet != null) _bubble(),
      ]),
    );
  }
}

class _Tail extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = C.bubble);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Step 2: every pet can have its own home-screen widget. In the app you can
/// add one right here; on the web the copy points to the app.
class GetAppScreen extends StatefulWidget {
  const GetAppScreen({super.key});

  @override
  State<GetAppScreen> createState() => _GetAppScreenState();
}

class _GetAppScreenState extends State<GetAppScreen> {
  String? _petId; // which adopted pet the preview (and the widget) shows
  bool _apkNote = false; // shown once the Android APK button is tapped

  @override
  Widget build(BuildContext context) {
    final mine = Pp.state.adopted.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
    final pet = mine.where((p) => p.id == _petId).firstOrNull ?? (mine.isEmpty ? null : mine.first);
    final app = WidgetBridge.supported;
    final name = pet == null ? 'your pet' : Pp.state.nameOf(pet.id, pet.name);
    final many = mine.length > 1;
    final who = many ? 'Your pets want' : '$name wants';
    final what = many ? 'them as widgets' : 'them as a widget';
    final body = app
        ? '$who a spot on your home screen. You can add $what and boop them whenever.'
        : '$who a spot on your home screen. Get the app to add $what and boop them whenever.';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(20, 32, 20, 20), children: [
                  Text('Step 2 of 2', style: px(13, color: C.mute)),
                  const SizedBox(height: 6),
                  Text('Move them in', style: titleStyle(36)),
                  const SizedBox(height: 8),
                  Text(body, style: px(15, color: C.mute, height: 1.4)),
                  const SizedBox(height: 18),
                  if (pet != null) _WidgetPreview(key: ValueKey(pet.id), pet: pet),
                  if (many) ...[
                    const SizedBox(height: 12),
                    // Same height for every chip, even when one name wraps.
                    IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (var i = 0; i < mine.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: _PetChip(pet: mine[i], selected: mine[i].id == pet?.id, onTap: () => setState(() => _petId = mine[i].id))),
                      ],
                      ]),
                    ),
                  ],
                  if (!app && _apkNote) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Android: open the downloaded quippets.apk and allow installs from your browser if your phone asks. A Play Store version is on its way.',
                      style: px(13, color: C.mute, height: 1.4),
                    ),
                  ],
                ]),
              ),
              // Sticky footer, same as step 1.
              Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                decoration: const BoxDecoration(color: C.bar, border: Border(top: BorderSide(color: C.raised))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (app) ...[
                    if (pet != null)
                      PrimaryButton('Add $name to home screen', height: 52, icon: const PxIcon('plus', size: 14, color: C.onAccent), onTap: () async {
                        final ok = await WidgetSync.i.addToHomeScreen(pet);
                        if (!ok && context.mounted) {
                          toast(context, 'Long-press your home screen, tap Widgets, and find Quippets.');
                        }
                        Pp.state.finishGetApp();
                      }),
                    const SizedBox(height: 8),
                    SecondaryButton('Maybe later', height: 44, onTap: Pp.state.finishGetApp),
                  ] else ...[
                    StoreButtons(
                      fill: true,
                      onAndroid: StoreLinks.androidIsApk && StoreLinks.android != null ? () => setState(() => _apkNote = true) : null,
                    ),
                    const SizedBox(height: 10),
                    PrimaryButton('Continue on web', height: 52, icon: const PxIcon('globe', size: 16, color: C.onAccent), onTap: Pp.state.finishGetApp),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A small pick-a-pet chip under the widget preview: switches which pet the
/// preview (and the Add button) is for.
class _PetChip extends StatelessWidget {
  final Pet pet;
  final bool selected;
  final VoidCallback onTap;
  const _PetChip({required this.pet, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: Pressable(
          onTap: onTap,
          selected: selected,
          radius: 12,
          color: selected ? C.raised : C.surface,
          border: Border.all(color: selected ? C.accent : C.surface, width: 2),
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          // Sprite above the name, which may wrap to two lines
          // ("Gingerbread man" on a 360px phone).
          child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            PetSprite(pet, size: 28),
            const SizedBox(height: 4),
            Text(
              Pp.state.nameOf(pet.id, pet.name),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: px(12, w: selected ? 700 : 400, height: 1.15),
            ),
          ]),
        ),
      );
}

class _WidgetPreview extends StatefulWidget {
  final Pet pet;
  const _WidgetPreview({super.key, required this.pet});

  @override
  State<_WidgetPreview> createState() => _WidgetPreviewState();
}

/// Works like the home-screen widget will: tap to boop, the pet hops and
/// says a fresh Random line. Riddles reveal their answer on the next tap.
class _WidgetPreviewState extends State<_WidgetPreview> with SingleTickerProviderStateMixin {
  late Line _line;
  bool _showAnswer = false;
  int _hop = 0;
  int _taps = 0;

  final SceneFx _scene = SceneFx();
  final ValueNotifier<double> _clock = ValueNotifier(0);
  final Stopwatch _sw = Stopwatch()..start();
  Timer? _idle;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  Size _sceneSize = Size.zero;
  final double _daylight = sceneDaylight();

  Pet get pet => widget.pet;

  @override
  void dispose() {
    _idle?.cancel();
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) {
      final nowE = _sw.elapsed;
      final dt = _last == Duration.zero ? 16.7 : min(120.0, (nowE - _last).inMicroseconds / 1000);
      _last = nowE;
      if (!mounted) return;
      final reduce = MediaQuery.of(context).disableAnimations;
      _scene.step(dt, _clock.value + dt, _sceneSize, pet.habitat, .72, reduce, _daylight);
      _clock.value += dt;
      // Same pacing as the pet stage: full speed only while reacting.
      final level = _scene.activity;
      if (level < 2) {
        _ticker.stop();
        _idle?.cancel();
        _idle = Timer(Duration(milliseconds: reduce ? 500 : (level == 1 ? 50 : 100)), () {
          _idle = null;
          if (mounted && !_ticker.isActive) _ticker.start();
        });
      }
    })
      ..start();
    _line = pet.puns.isNotEmpty
        ? Line(catMeta[Cat.pun]!.tag, catMeta[Cat.pun]!.dot, pet.puns.first, cat: Cat.pun)
        : Line(catMeta[Cat.sound]!.tag, catMeta[Cat.sound]!.dot, pet.soundLine, cat: Cat.sound);
  }

  void _tap() {
    Sfx.i.play(pet.sound);
    Sfx.i.tick();
    Pp.state.boop(pet.id);
    _idle?.cancel();
    if (!_ticker.isActive) _ticker.start();
    final feet = Offset(16 + 48, _sceneSize.height - 14);
    if ((_taps + 1) % 10 == 0) {
      _scene.combo(feet, _daylight);
    } else {
      _scene.boop(feet);
    }
    setState(() {
      _hop++;
      _taps++;
      if (_line.answer != null && !_showAnswer) {
        _showAnswer = true;
      } else {
        _showAnswer = false;
        _line = Pp.picker.next(pet, Cat.random, Pp.state.nameOf(pet.id, pet.name));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    final name = Pp.state.nameOf(pet.id, pet.name);
    final text = _showAnswer ? _line.answer! : _line.text;
    return Semantics(
      button: true,
      label: 'Widget preview. Tap to boop $name. $name says: $text',
      child: Container(
        decoration: BoxDecoration(color: const Color(0xFF0E2238), borderRadius: BorderRadius.circular(22)),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('9:41', style: px(28, color: const Color(0xFFE2E9F4))),
            const Spacer(),
            AnimatedOpacity(
              opacity: _taps == 0 ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(8)),
                child: Text('Try it: tap the widget', style: px(12, w: 700, color: C.onAccent)),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _tap,
              child: Container(
                // Fixed size like a real widget: long lines end in "…".
                height: 150,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: habitatColor(pet.habitat)),
                child: Stack(fit: StackFit.expand, children: [
                  Positioned.fill(
                    child: LayoutBuilder(builder: (context, box) {
                      _sceneSize = Size(box.maxWidth, box.maxHeight);
                      return CustomPaint(
                        painter: ScenePainter(
                          fx: _scene,
                          habitat: pet.habitat,
                          daylight: _daylight,
                          clock: _clock,
                          reduce: reduce,
                        ),
                      );
                    }),
                  ),
                  Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  _hopper(PetSprite(pet, size: 96), reduce),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: AnimatedSwitcher(
                        duration: Duration(milliseconds: reduce ? 0 : 220),
                        transitionBuilder: (c, a) => ScaleTransition(
                          scale: Tween(begin: .85, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
                          alignment: Alignment.bottomLeft,
                          child: FadeTransition(opacity: a, child: c),
                        ),
                        child: _bubble(text, key: ValueKey('$_taps')),
                      ),
                    ),
                  ),
                ]),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _bubble(String text, {Key? key}) => Container(
        key: key,
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        decoration: BoxDecoration(color: C.bubble, borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: C.edge, offset: Offset(0, 4))]),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 6, height: 6, color: _line.dot),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                _showAnswer ? 'answer' : (_line.answer != null ? '${_line.tag} · tap to answer' : _line.tag),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: px(11, w: 700, color: C.onBubbleMute),
              ),
            ),
          ]),
          Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: px(14, w: 600, color: C.onBubble, height: 1.3)),
        ]),
      );

  Widget _hopper(Widget child, bool reduce) {
    if (_hop == 0 || reduce) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(_hop),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      child: child,
      builder: (context, t, c) {
        final lift = t < .7 ? sin(t / .7 * pi) * 18 : 0.0;
        final squash = t >= .7 ? sin((t - .7) / .3 * pi) * .14 : 0.0;
        return Transform.translate(
          offset: Offset(0, -lift),
          child: Transform.scale(scaleX: 1 + squash, scaleY: 1 - squash, alignment: Alignment.bottomCenter, child: c),
        );
      },
    );
  }
}
