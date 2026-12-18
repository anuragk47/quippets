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
import 'kit.dart';
import 'pet_screen.dart';
import 'settings_screen.dart';
import 'share_card.dart';
import 'widget_ui.dart';

enum NavTab { pet, all, settings }

/// Main app frame. Phones: header + content + bottom nav.
/// Desktop (>= 1200px): side rail + header + content.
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
  final GlobalKey _stageKey = GlobalKey();
  // The adopted pet's stage and personality row, for the first-run tips.
  final GlobalKey _tipStageKey = GlobalKey();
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
          final wide = box.maxWidth >= 1200;
          return _withTips(_frame(wide));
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
            personalityKey: _tipPersonalityKey,
            petName: s.nameOf(pet.id, pet.name),
            onDone: s.finishTips,
          ),
        ),
    ]);
  }

  Widget _frame(bool wide) {
    final content = _content(wide);
    if (wide) {
      return Scaffold(
        body: Row(children: [
          _SideRail(tab: _tab, petId: _petId, onPet: _openPet, onAll: _goAll, onSettings: () => setState(() => _tab = NavTab.settings)),
          const VerticalDivider(width: 1, thickness: 1, color: C.raised),
          Expanded(
            child: SafeArea(
              child: Column(children: [
                const _Header(wide: true),
                Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1160), child: content))),
              ]),
            ),
          ),
        ]),
      );
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          // Header, page and nav share one 720px column so their edges line up.
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: const _Header(wide: false))),
          const Divider(height: 1, thickness: 1, color: C.raised),
          const SizedBox(height: 12),
          Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: content))),
          _BottomNav(tab: _tab, petId: _petId, onPet: _openPet, onAll: _goAll, onSettings: () => setState(() => _tab = NavTab.settings)),
        ]),
      ),
    );
  }

  Widget _content(bool wide) {
    if (_tab == NavTab.pet && _petId != null) {
      return PetScreen(key: ValueKey('pet-$_petId'), petId: _petId!, wide: wide, stageKey: _tipStageKey, personalityKey: _tipPersonalityKey);
    }
    if (_tab == NavTab.settings) {
      return SettingsScreen(wide: wide, onChangePets: _goAll);
    }
    final v = _viewing;
    return Stack(children: [
      Positioned.fill(child: AllScreen(wide: wide, onOpen: _openFromAll)),
      if (v != null)
        Positioned.fill(
          child: _SlideOver(
            key: _slideKey,
            stageKey: _stageKey,
            onDismissed: () => setState(() => _viewing = null),
            child: PetScreen(
              key: ValueKey('view-$v'),
              petId: v,
              viewMode: true,
              wide: wide,
              stageKey: _stageKey,
              onBack: () => _slideKey.currentState?.dismiss(),
              onAdopted: _openPet,
            ),
          ),
        ),
    ]);
  }
}

class _Header extends StatelessWidget {
  final bool wide;
  const _Header({required this.wide});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 32 : 20, wide ? 10 : 12, wide ? 32 : 20, wide ? 6 : 12),
      child: Row(children: [
        if (!wide) Text('Quippets', style: titleStyle(22)),
        const Spacer(),
        // The app has no "get the app" buttons.
        if (!kIsWeb)
          const SizedBox(height: 34)
        else if (wide) ...[
          Text('Widgets live in the app', style: px(13, color: C.mute)),
          const SizedBox(width: 12),
          const StoreButtons(compact: true),
        ] else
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
    );
  }
}

class _NavItem extends StatelessWidget {
  final Widget icon;
  final String label;
  final bool selected;
  final bool dashed;
  final VoidCallback onTap;
  final bool horizontal;
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap, this.dashed = false, this.horizontal = false});

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      width: 44,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? C.raised : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: selected ? Border.all(color: C.accent, width: 2) : (dashed ? Border.all(color: C.line, width: 2) : null),
      ),
      child: icon,
    );
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(horizontal ? 15 : 12, w: selected ? 600 : 400, color: selected ? C.ink : C.mute));
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: horizontal ? 6 : 4, horizontal: horizontal ? 8 : 2),
            child: horizontal
                ? Row(children: [tile, const SizedBox(width: 10), Expanded(child: text)])
                : Column(mainAxisSize: MainAxisSize.min, children: [tile, const SizedBox(height: 3), text]),
          ),
        ),
      ),
    );
  }
}

List<_NavItem> _items(NavTab tab, String? petId, ValueChanged<String> onPet, VoidCallback onAll, bool horizontal) {
  final s = Pp.state;
  final pets = s.adopted.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
  return [
    for (final p in pets)
      _NavItem(
        icon: PetSprite(p, size: 32),
        label: s.nameOf(p.id, p.name),
        selected: tab == NavTab.pet && petId == p.id,
        onTap: () => onPet(p.id),
        horizontal: horizontal,
      ),
    if (pets.length < AppState.maxPets)
      _NavItem(icon: const PxIcon('plus', size: 14, color: C.mute), label: 'Adopt', selected: false, dashed: true, onTap: onAll, horizontal: horizontal),
    _NavItem(
      icon: PxIcon('grid', size: 18, color: tab == NavTab.all ? C.accent : C.mute),
      label: 'All pets',
      selected: tab == NavTab.all,
      onTap: onAll,
      horizontal: horizontal,
    ),
  ];
}

class _BottomNav extends StatelessWidget {
  final NavTab tab;
  final String? petId;
  final ValueChanged<String> onPet;
  final VoidCallback onAll;
  final VoidCallback onSettings;
  const _BottomNav({required this.tab, required this.petId, required this.onPet, required this.onAll, required this.onSettings});

  @override
  Widget build(BuildContext context) {
    final items = _items(tab, petId, onPet, onAll, false);
    return Container(
      decoration: const BoxDecoration(color: C.bar, border: Border(top: BorderSide(color: C.raised))),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final i in items) Expanded(child: i),
                Expanded(
                  child: _NavItem(
                    icon: PxIcon('gear', size: 18, color: tab == NavTab.settings ? C.accent : C.mute),
                    label: 'Settings',
                    selected: tab == NavTab.settings,
                    onTap: onSettings,
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SideRail extends StatelessWidget {
  final NavTab tab;
  final String? petId;
  final ValueChanged<String> onPet;
  final VoidCallback onAll;
  final VoidCallback onSettings;
  const _SideRail({required this.tab, required this.petId, required this.onPet, required this.onAll, required this.onSettings});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 232,
      color: C.bar,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Quippets', style: titleStyle(28)),
            const SizedBox(height: 24),
            Text('Your pets', style: px(13, color: C.mute)),
            const SizedBox(height: 6),
            ..._items(tab, petId, onPet, onAll, true),
            const Spacer(),
            const Divider(color: C.raised),
            _NavItem(
              icon: PxIcon('gear', size: 18, color: tab == NavTab.settings ? C.accent : C.mute),
              label: 'Settings',
              selected: tab == NavTab.settings,
              onTap: onSettings,
              horizontal: true,
            ),
          ]),
        ),
      ),
    );
  }
}

/// A page that slides in from the right over All pets, and slides away on a
/// left-to-right swipe (or the back link). Swipes that start on the pet's
/// stage are left alone so tossing the pet still works.
class _SlideOver extends StatefulWidget {
  final Widget child;
  final VoidCallback onDismissed;
  final GlobalKey stageKey;
  const _SlideOver({super.key, required this.child, required this.onDismissed, required this.stageKey});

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

  bool _onStage(Offset global) {
    final box = widget.stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return false;
    return (box.localToGlobal(Offset.zero) & box.size).contains(global);
  }

  void _down(PointerDownEvent e) {
    _start = e.position;
    _tracking = false;
    _ignore = _onStage(e.position) || _closing;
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
