import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/tokens.dart';
import '../core/widget_bridge.dart';
import 'all_screen.dart';
import 'first_run_tips.dart';
import 'floating_footer.dart';
import 'kit.dart';
import 'pet_layout.dart';
import 'pet_screen.dart';
import 'settings_screen.dart';
import 'share_card.dart';
import 'widget_ui.dart';

enum NavTab { pet, all, settings }

/// Main app frame: a pet's page fills the screen; All pets and Settings are
/// lists under a header. One navigation pill floats over all of them (see
/// PetLayout for where).
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  NavTab _tab = NavTab.pet;
  String? _petId;
  String? _viewing; // a not-adopted pet opened from All pets
  final GlobalKey<_SlideOverState> _slideKey = GlobalKey();
  // The card of a pet opened from All pets: swiping back can start on it.
  final GlobalKey _viewCardKey = GlobalKey();
  // The adopted pet's stage, card and personality row, for the first-run tips.
  final GlobalKey _tipStageKey = GlobalKey();
  final GlobalKey _tipCardKey = GlobalKey();
  final GlobalKey _tipPersonalityKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final s = Pp.state;
    _petId = s.lastPet != null && s.isAdopted(s.lastPet!) ? s.lastPet : (s.adopted.isEmpty ? null : s.adopted.first);
    if (_petId == null) _tab = NavTab.all;
    WidgetBridge.link.addListener(_onLink);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onLink();
      // Opened from a shared picture's link: show that pet.
      final shared = takeSharedPet();
      if (shared == null || !mounted) return;
      if (Pp.state.isAdopted(shared.id)) {
        _openPet(shared.id);
      } else {
        // Not one of theirs: show it over All pets, where it can be adopted.
        setState(() {
          _tab = NavTab.all;
          _viewing = shared.id;
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetBridge.link.removeListener(_onLink);
    super.dispose();
  }

  /// Taps on a home-screen widget open quippets://pet/<id> or
  /// quippets://customise/<widgetId>.
  void _onLink() {
    final u = WidgetBridge.link.value;
    if (u == null || !mounted) return;
    WidgetBridge.link.value = null;
    final parts = [u.host, ...u.pathSegments].where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return;
    if (parts[0] == 'pet') {
      // quippets://pet/<id>?tag=..&dot=#rrggbb&text=..&answer=..
      final q = u.queryParameters;
      final text = q['text'];
      if (text != null && text.isNotEmpty) {
        final tag = (q['tag'] ?? '').replaceAll(' · tap to answer', '');
        final answer = q['answer'];
        WidgetBridge.openedLine.value = (
          parts[1],
          Line(tag, hex(q['dot'] ?? '#A79FC4'), text, answer: (answer == null || answer.isEmpty) ? null : answer),
        );
      }
      _openFromAll(parts[1]);
    } else if (parts[0] == 'customise') {
      final id = int.tryParse(parts[1]);
      if (id != null) showWidgetCustomise(context, id);
    }
  }

  void _openPet(String id) {
    setState(() {
      _tab = NavTab.pet;
      _petId = id;
      _viewing = null;
    });
    Pp.state.setLastPet(id);
  }

  void _openFromAll(String id) {
    if (Pp.state.isAdopted(id)) {
      _openPet(id);
    } else {
      setState(() => _viewing = id);
    }
  }

  void _goAll() => setState(() {
        _tab = NavTab.all;
        _viewing = null;
      });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Pp.state,
      builder: (context, _) {
        final s = Pp.state;
        if (_petId != null && !s.isAdopted(_petId!)) {
          _petId = s.adopted.isEmpty ? null : s.adopted.first;
        }
        if (_tab == NavTab.pet && _petId == null) _tab = NavTab.all;

        return LayoutBuilder(builder: (context, box) {
          final layout = PetLayout.of(
            box.biggest,
            pad: MediaQuery.of(context).viewPadding,
            textScale: PetLayout.textScaleOf(context),
            web: kIsWeb,
          );
          return _withTips(_frame(layout));
        });
      },
    );
  }

  /// Right after onboarding, the first-run tips sit over the pet page.
  Widget _withTips(Widget frame) {
    final s = Pp.state;
    final id = _petId;
    final pet = id == null ? null : Pp.reg.byId(id);
    final show = s.tipsPending && _tab == NavTab.pet && _viewing == null;
    return Stack(children: [
      Positioned.fill(child: frame),
      if (show && pet != null)
        Positioned.fill(
          child: FirstRunTips(
            key: const ValueKey('first-run-tips'),
            stageKey: _tipStageKey,
            cardKey: _tipCardKey,
            personalityKey: _tipPersonalityKey,
            petName: s.nameOf(pet.id, pet.name),
            onDone: s.finishTips,
          ),
        ),
    ]);
  }

  /// The page, a pet opened from All pets sliding in over it, and the
  /// navigation pill floating on top of everything.
  Widget _frame(PetLayout l) {
    final onPet = _tab == NavTab.pet && _petId != null;
    final v = onPet || _tab == NavTab.settings ? null : _viewing;
    // Pet pages show the Quippets name on the web only.
    final petHeader = kIsWeb ? _Header(size: l.size, onPet: true, stores: l.storeButtons) : null;
    return Scaffold(
      // Sheets with a text field make room for the keyboard themselves.
      resizeToAvoidBottomInset: false,
      body: Stack(fit: StackFit.expand, children: [
        if (onPet)
          Positioned.fill(
            key: const ValueKey('page-pet'),
            child: PetScreen(
              key: ValueKey('pet-$_petId'),
              petId: _petId!,
              layout: l,
              header: petHeader,
              stageKey: _tipStageKey,
              cardKey: _tipCardKey,
              personalityKey: _tipPersonalityKey,
            ),
          )
        else
          Positioned.fill(key: const ValueKey('page-list'), child: RepaintBoundary(child: _list(l))),
        if (v != null)
          Positioned.fill(
            key: const ValueKey('page-view'),
            child: _SlideOver(
              key: _slideKey,
              cardKey: _viewCardKey,
              onDismissed: () => setState(() => _viewing = null),
              child: PetScreen(
                key: ValueKey('view-$v'),
                petId: v,
                viewMode: true,
                layout: l,
                header: petHeader,
                cardKey: _viewCardKey,
                onBack: () => _slideKey.currentState?.dismiss(),
                onAdopted: _openPet,
              ),
            ),
          ),
        Positioned(
          key: const ValueKey('nav'),
          left: l.side ? null : 0,
          right: l.side ? l.navRight : 0,
          bottom: l.navBottom,
          child: Center(
            widthFactor: l.side ? 1 : null,
            heightFactor: 1,
            // Its own layer: nothing here changes while a page scrolls or a pet plays.
            child: RepaintBoundary(
              child: Uri.base.queryParameters.containsKey('nopill') && _tab == NavTab.all ? const SizedBox() : _NavPill(
              tab: onPet ? NavTab.pet : _tab,
              petId: _petId,
              vertical: l.side,
              labels: l.labels,
              maxExtent: l.side ? l.size.height - l.navBottom - 8 : l.size.width - 16,
              onPet: _openPet,
              onAll: _goAll,
              onSettings: () => setState(() => _tab = NavTab.settings),
            )),
          ),
        ),
      ]),
    );
  }

  /// All pets and Settings: the header, then a list that scrolls under the pill.
  Widget _list(PetLayout l) {
    final wide = l.size.width >= 1200;
    final content = _tab == NavTab.settings
        ? SettingsScreen(wide: wide, bottom: l.listBottom, onChangePets: _goAll)
        : AllScreen(wide: wide, bottom: l.listBottom, onOpen: _openFromAll);
    Widget column(double maxWidth, Widget child) => Padding(
          padding: EdgeInsets.only(right: l.listRight),
          child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child)),
        );
    final header = _Header(size: l.size, onPet: false, stores: l.storeButtons);
    return Stack(children: [
      Positioned.fill(
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            if (wide) ...[
              header,
              Expanded(child: column(1160, content)),
            ] else ...[
              // Header and page share one 720px column so their edges line up.
              Padding(
                padding: EdgeInsets.only(right: l.listRight),
                child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: header)),
              ),
              const Divider(height: 1, thickness: 1, color: C.raised),
              const SizedBox(height: 12),
              Expanded(child: column(720, content)),
            ],
          ]),
        ),
      ),
      if (!l.side && !Uri.base.queryParameters.containsKey('nofade')) const Positioned(left: 0, right: 0, bottom: 0, height: 120, child: RepaintBoundary(child: BottomFade())),
    ]);
  }
}

/// The Quippets name at the top left and, on the web, the way to the apps.
class _Header extends StatelessWidget {
  final Size size;

  /// Over a pet's habitat: narrow web windows have "Get the app" in the
  /// pet's card instead.
  final bool onPet;
  final bool stores;
  const _Header({required this.size, required this.onPet, required this.stores});

  @override
  Widget build(BuildContext context) {
    final wide = size.width >= 1200;
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 32 : 20, wide ? 18 : 12, wide ? 32 : 20, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 34),
        child: Row(children: [
          IgnorePointer(child: Text('Quippets', style: titleStyle(wide ? 28 : 22))),
          const Spacer(),
          // The apps have no "get the app" buttons.
          if (kIsWeb && stores) ...[
            IgnorePointer(child: Text('Widgets live in the app', style: px(13, color: onPet ? C.ink : C.mute))),
            const SizedBox(width: 12),
            const StoreButtons(compact: true),
          ] else if (kIsWeb && !onPet)
            // Quiet outline button: the page's own action keeps the yellow.
            Pressable(
              onTap: () => showGetApp(context),
              height: 34,
              radius: 10,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              color: Colors.transparent,
              pressedColor: C.raised,
              border: Border.all(color: C.line, width: 1.5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const PxIcon('download', size: 12, color: C.ink),
                const SizedBox(width: 6),
                Text('Get the app', style: px(13, w: 600, color: C.ink)),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// The navigation: your pets, All pets and Settings in one floating pill.
/// Icons only on phones, with names on iPad and desktop. The page you're on
/// has a wide yellow outline.
class _NavPill extends StatelessWidget {
  final NavTab tab;
  final String? petId;
  final bool vertical;
  final bool labels;
  final double maxExtent;
  final ValueChanged<String> onPet;
  final VoidCallback onAll;
  final VoidCallback onSettings;
  const _NavPill({
    required this.tab,
    required this.petId,
    required this.vertical,
    required this.labels,
    required this.maxExtent,
    required this.onPet,
    required this.onAll,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final s = Pp.state;
    final pets = s.adopted.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
    Widget item({required Widget icon, required String label, required bool selected, required VoidCallback onTap, bool pet = false}) => _PillItem(
          icon: icon,
          label: label,
          selected: selected,
          onTap: onTap,
          vertical: vertical,
          labelled: labels,
          labelLeft: pet ? 11 : 16,
        );
    final items = <Widget>[
      for (final p in pets)
        item(
          icon: PetSprite(p, size: 32),
          label: s.nameOf(p.id, p.name),
          selected: tab == NavTab.pet && petId == p.id,
          onTap: () => onPet(p.id),
          pet: true,
        ),
      if (pets.length < AppState.maxPets)
        Padding(
          padding: vertical ? const EdgeInsets.only(top: 6, bottom: 4) : const EdgeInsets.only(left: 8, right: 4),
          child: CustomPaint(
            painter: const _DashedPill(),
            child: _PillItem(
              icon: const PxIcon('plus', size: 14, color: C.mute),
              label: 'Adopt a pet',
              selected: false,
              onTap: onAll,
              vertical: vertical,
              labelled: false,
            ),
          ),
        ),
      Container(
        width: vertical ? 24 : 2,
        height: vertical ? 2 : 24,
        margin: vertical ? const EdgeInsets.symmetric(vertical: 4) : const EdgeInsets.symmetric(horizontal: 4),
        color: C.surfaceEdge,
      ),
      item(
        icon: PxIcon('grid', size: 20, color: tab == NavTab.all ? C.accent : C.mute),
        label: 'All pets',
        selected: tab == NavTab.all,
        onTap: onAll,
      ),
      item(
        icon: PxIcon('gear', size: 22, color: tab == NavTab.settings ? C.accent : C.mute),
        label: 'Settings',
        selected: tab == NavTab.settings,
        onTap: onSettings,
      ),
    ];
    final gap = vertical || labels ? 4.0 : 0.0;
    final spaced = [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0 && gap > 0) SizedBox(width: vertical ? 0 : gap, height: vertical ? gap : 0),
        items[i],
      ],
    ];
    return ConstrainedBox(
      constraints: vertical ? BoxConstraints(maxHeight: max(0, maxExtent)) : BoxConstraints(maxWidth: max(0, maxExtent)),
      // Very narrow windows and very long names: the whole pill shrinks.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: MediaQuery.withNoTextScaling(
          child: DecoratedBox(
            decoration: floating(vertical ? 35 : 999),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: EdgeInsets.all(labels ? 8 : 6),
                child: Flex(direction: vertical ? Axis.vertical : Axis.horizontal, mainAxisSize: MainAxisSize.min, children: spaced),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillItem extends StatelessWidget {
  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool vertical;
  final bool labelled;
  final double labelLeft;
  const _PillItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.vertical,
    required this.labelled,
    this.labelLeft = 16,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        label: label,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: labelled ? null : (vertical ? 56 : 64),
              height: labelled ? 56 : (vertical ? 46 : 48),
              padding: labelled ? EdgeInsets.only(left: labelLeft, right: 18) : null,
              alignment: labelled ? null : Alignment.center,
              // The outline is drawn on top, so being selected moves nothing.
              decoration: BoxDecoration(color: selected ? C.raised : null, borderRadius: BorderRadius.circular(999)),
              foregroundDecoration: selected ? BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: C.accent, width: 2)) : null,
              child: labelled
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      icon,
                      const SizedBox(width: 8),
                      Text(label, style: px(15, w: 600, color: selected ? C.ink : C.mute)),
                    ])
                  : icon,
            ),
          ),
        ),
      );
}

/// The empty spot's dashed outline.
class _DashedPill extends CustomPainter {
  const _DashedPill();

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(1);
    final path = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide / 2)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF7A6FA8);
    for (final m in path.computeMetrics()) {
      final n = (m.length / 9).round();
      final step = m.length / n;
      for (var i = 0; i < n; i++) {
        canvas.drawPath(m.extractPath(i * step, i * step + step * .55), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPill old) => false;
}

/// A page that slides in from the right over All pets, and slides away on a
/// left-to-right swipe (or the back button). The pet's habitat fills the page,
/// so swipes start at the left edge or on the card; anywhere else they're
/// left alone so tossing the pet still works.
class _SlideOver extends StatefulWidget {
  final Widget child;
  final VoidCallback onDismissed;
  final GlobalKey cardKey;
  const _SlideOver({super.key, required this.child, required this.onDismissed, required this.cardKey});

  @override
  State<_SlideOver> createState() => _SlideOverState();
}

class _SlideOverState extends State<_SlideOver> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
  bool _closing = false;
  Offset? _start;
  bool _tracking = false;
  bool _ignore = false;
  double _width = 1;
  double _lastDx = 0;
  Duration _lastT = Duration.zero;
  double _vel = 0; // px per ms
  double _grabDx = 0; // finger offset when the drag took over
  double _grabValue = 1; // controller value when the drag took over

  @override
  void initState() {
    super.initState();
    // The controller value IS the position (1 = fully in); curves are applied
    // by the animations themselves, never again in build, so a drag can take
    // over or let go without a jump.
    _c.animateTo(1, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _reduce => MediaQuery.of(context).disableAnimations;

  void dismiss() {
    if (_closing) return;
    _closing = true;
    if (_reduce) {
      widget.onDismissed();
      return;
    }
    final ms = (240 * _c.value).round().clamp(90, 240);
    _c.animateTo(0, duration: Duration(milliseconds: ms), curve: _tracking ? Curves.easeOutCubic : Curves.easeInCubic).whenComplete(() {
      if (mounted) widget.onDismissed();
    });
  }

  bool _canSwipe(PointerDownEvent e) {
    if (e.localPosition.dx < PetScreen.backEdge) return true;
    final box = widget.cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return false;
    return (box.localToGlobal(Offset.zero) & box.size).contains(e.position);
  }

  void _down(PointerDownEvent e) {
    _start = e.position;
    _tracking = false;
    _ignore = _closing || !_canSwipe(e);
    _vel = 0;
    _lastDx = 0;
    _lastT = e.timeStamp;
  }

  void _move(PointerMoveEvent e) {
    final s = _start;
    if (s == null || _ignore) return;
    final d = e.position - s;
    if (!_tracking) {
      if (d.dy.abs() > 10 && d.dy.abs() > d.dx.abs()) {
        _ignore = true; // a scroll, not a swipe
        return;
      }
      if (d.dx > 10 && d.dx > d.dy.abs() * 1.2) {
        _tracking = true;
        _c.stop();
        _grabDx = 0; // follow the finger from where it went down
        _grabValue = _c.value;
      }
      if (!_tracking) return;
    }
    final dt = max(1.0, (e.timeStamp - _lastT).inMicroseconds / 1000);
    _vel = .7 * _vel + .3 * ((d.dx - _lastDx) / dt);
    _lastDx = d.dx;
    _lastT = e.timeStamp;
    _c.value = (_grabValue - max(0.0, d.dx - _grabDx) / _width).clamp(0.0, 1.0);
  }

  void _up(PointerEvent e) {
    if (_tracking) {
      if (_c.value < .7 || _vel > .5) {
        dismiss();
      } else {
        _c.animateTo(1, duration: const Duration(milliseconds: 200), curve: Curves.easeOutCubic);
      }
    }
    _tracking = false;
    _start = null;
  }

  @override
  Widget build(BuildContext context) {
    if (_reduce && !_closing) _c.value = 1;
    return LayoutBuilder(builder: (context, box) {
      _width = max(1.0, box.maxWidth);
      return Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedBuilder(
          animation: _c,
          // Its own layer, so sliding moves pixels instead of repainting.
          child: RepaintBoundary(
            child: Container(
            decoration: const BoxDecoration(
              color: C.bg,
              boxShadow: [BoxShadow(color: Color(0x55000000), offset: Offset(-4, 0))],
            ),
            child: widget.child,
          ),
          ),
          builder: (context, child) {
            final v = _c.value;
            return Stack(children: [
              Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Color.fromARGB((90 * v).round(), 0, 0, 0)))),
              Transform.translate(offset: Offset((1 - v) * _width, 0), child: child),
            ]);
          },
        ),
      );
    });
  }
}
