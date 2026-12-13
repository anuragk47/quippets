import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/tokens.dart';
import 'all_screen.dart';
import 'kit.dart';
import 'pet_screen.dart';
import 'settings_screen.dart';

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

  @override
  void initState() {
    super.initState();
    final s = Pp.state;
    _petId = s.lastPet != null && s.isAdopted(s.lastPet!) ? s.lastPet : (s.adopted.isEmpty ? null : s.adopted.first);
    if (_petId == null) _tab = NavTab.all;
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
                const _Header(wide: false),
                Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: content))),
                _BottomNav(tab: _tab, petId: _petId, onPet: _openPet, onAll: _goAll, onSettings: () => setState(() => _tab = NavTab.settings)),
              ]),
            ),
          );
        });
      },
    );
  }

  Widget _content(bool wide) {
    if (_tab == NavTab.pet && _petId != null) {
      return PetScreen(key: ValueKey('pet-$_petId'), petId: _petId!, wide: wide);
    }
    if (_tab == NavTab.settings) {
      return SettingsScreen(wide: wide, onChangePets: _goAll);
    }
    final v = _viewing;
    if (v != null) {
      return PetScreen(
        key: ValueKey('view-$v'),
        petId: v,
        viewMode: true,
        wide: wide,
        onBack: () => setState(() => _viewing = null),
        onAdopted: _openPet,
      );
    }
    return AllScreen(wide: wide, onOpen: _openFromAll);
  }
}

class _Header extends StatelessWidget {
  final bool wide;
  const _Header({required this.wide});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 32 : 20, 10, wide ? 32 : 12, 6),
      child: Row(children: [
        if (!wide) Text('Quippets', style: titleStyle(22)),
        const Spacer(),
        if (wide) ...[
          Text('Widgets live in the app', style: px(13, color: C.mute)),
          const SizedBox(width: 12),
          const StoreButtons(compact: true),
        ] else
          Pressable(
            onTap: () => showGetApp(context),
            height: 36,
            radius: 10,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: C.ink,
            pressedColor: const Color(0xFFDCD6EA),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const PxIcon('download', size: 12, color: C.onBubble),
              const SizedBox(width: 6),
              Text('Get the app', style: px(13, w: 700, color: C.onBubble)),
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
            constraints: const BoxConstraints(maxWidth: 640),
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
