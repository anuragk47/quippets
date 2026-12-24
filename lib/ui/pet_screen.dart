import 'package:flutter/foundation.dart' show kIsWeb, setEquals;
import 'package:material_ui/material_ui.dart';

import '../core/app.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widget_bridge.dart';
import '../core/widget_sync.dart';
import '../stage/pet_stage.dart';
import 'kit.dart';
import 'pet_layout.dart';
import 'pickers.dart';
import 'share_card.dart';
import 'widget_ui.dart';

/// A pet's page: its habitat fills the screen, the pet stands on it, and one
/// card holds its name, boops, personality, share and one action.
/// [viewMode] = not adopted yet (opened from All pets): you can boop it and
/// change what it says, then adopt or swap.
class PetScreen extends StatefulWidget {
  final String petId;
  final bool viewMode;
  final PetLayout layout;
  final VoidCallback? onBack;
  final ValueChanged<String>? onAdopted;

  /// The web's top row (Quippets name, app buttons). The apps have none here.
  final Widget? header;

  /// Wraps the stage, for the first-run tips.
  final GlobalKey? stageKey;

  /// Wraps the card, for the first-run tips and swiping back.
  final GlobalKey? cardKey;

  /// Wraps the personality row, for the first-run tips' spotlight.
  final GlobalKey? personalityKey;
  const PetScreen({
    super.key,
    required this.petId,
    required this.layout,
    this.viewMode = false,
    this.onBack,
    this.onAdopted,
    this.header,
    this.stageKey,
    this.cardKey,
    this.personalityKey,
  });

  /// Swiping back starts within this distance of the left edge.
  static const backEdge = 40.0;

  @override
  State<PetScreen> createState() => _PetScreenState();
}

class _PetScreenState extends State<PetScreen> {
  final _boops = BoopSignal();
  final _stage = GlobalKey(); // the pet carries on when the glide restarts

  /// Pets that live on a home-screen widget; null until first asked. Kept
  /// between pages, so the pet starts in the right place on the next one.
  static Set<String>? _onWidgets;

  @override
  void initState() {
    super.initState();
    if (!WidgetBridge.supported) return;
    WidgetBridge.changes.addListener(_checkWidgets);
    _checkWidgets();
  }

  @override
  void dispose() {
    WidgetBridge.changes.removeListener(_checkWidgets);
    _boops.dispose();
    super.dispose();
  }

  Future<void> _checkWidgets() async {
    final now = await WidgetSync.i.petsOnWidgets();
    final was = _onWidgets;
    _onWidgets = now;
    if (mounted && (was == null || !setEquals(was, now))) setState(() {});
  }

  bool get _homeOffer {
    final on = _onWidgets;
    return WidgetBridge.supported && !widget.viewMode && !Pp.state.hideHomeOffer && on != null && !on.contains(widget.petId);
  }

  @override
  Widget build(BuildContext context) {
    final petId = widget.petId, viewMode = widget.viewMode, layout = widget.layout, header = widget.header;
    final onBack = widget.onBack, onAdopted = widget.onAdopted;
    final pet = Pp.reg.byId(petId);
    if (pet == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: Pp.state,
      builder: (context, _) {
        final s = Pp.state;
        final name = s.nameOf(pet.id, pet.name);
        final mode = Says.parse(s.says[pet.id]);
        final pad = MediaQuery.of(context).padding;
        final l = layout;
        final getApp = kIsWeb && !viewMode && !l.storeButtons;
        final homeOffer = _homeOffer;
        // The pet stands right above the card, so it glides down when the
        // last row goes away. The first-run tip is as tall as the full card.
        final high = viewMode || getApp || homeOffer || s.tipsPending;
        final placed = !WidgetBridge.supported || _onWidgets != null;
        return Stack(fit: StackFit.expand, children: [
          Positioned.fill(
            child: KeyedSubtree(
              key: widget.stageKey,
              child: TweenAnimationBuilder<double>(
                // Until we know what's on the home screen, nothing to glide from.
                key: ValueKey(placed),
                tween: Tween(end: high ? 0 : 1),
                duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 360),
                curve: Curves.easeInOutCubic,
                builder: (context, down, _) => PetStage(
                  key: _stage,
                  pet: pet,
                  displayName: name,
                  frame: l.frameAt(down),
                  boops: _boops,
                  edgeGuard: viewMode ? PetScreen.backEdge : 0,
                  nextLine: () => Pp.picker.next(pet, Says.parse(Pp.state.says[pet.id]), Pp.state.nameOf(pet.id, pet.name)),
                  cheesyLine: () => Pp.picker.cheesy(pet),
                  onBoop: () {
                    Pp.state.boop(pet.id);
                  },
                  onLine: (l) => lastLineOf(pet.id).value = l,
                ),
              ),
            ),
          ),
          if (header != null) Positioned(top: pad.top, left: 0, right: 0, child: header),
          if (viewMode)
            Positioned(
              top: header != null ? pad.top + 60 : pad.top + (pad.top > 50 ? 0 : 12),
              left: pad.left + (l.size.width < 600 ? 16 : 32),
              child: _BackPill(onBack: onBack),
            ),
          Positioned(
            left: l.cardLeft,
            width: l.cardWidth,
            bottom: l.cardBottom,
            child: KeyedSubtree(
              key: widget.cardKey,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                // Anywhere on the card that isn't a button boops the pet too.
                // (Screen readers have the pet itself for that.)
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: _boops.boop,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                      decoration: floating(cardRadius),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _Header(pet: pet, name: name, viewMode: viewMode, onBoop: _boops.boop),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                            child: KeyedSubtree(key: widget.personalityKey, child: _SaysRow(label: mode.label, onTap: () => _openSays(context, pet, name))),
                          ),
                          const SizedBox(width: 8),
                          ShareButton(key: ValueKey('share-${pet.id}'), pet: pet, name: name, height: 52, radius: 18, color: C.raised),
                        ]),
                        if (viewMode)
                          Padding(padding: const EdgeInsets.only(top: 12), child: _Adopt(pet: pet, onAdopted: onAdopted))
                        else if (getApp)
                          const Padding(padding: EdgeInsets.only(top: 12), child: _GetAppRow())
                        else if (homeOffer)
                          HomeOffer(pet: pet),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }

  void _openSays(BuildContext context, Pet pet, String name) {
    // Every tick saves straight away; Done (or pulling the sheet down) closes.
    final says = SaysController(Says.parse(Pp.state.says[pet.id]));
    says.addListener(() => Pp.state.setSays(pet.id, says.value.encode()));
    showPxSheet<void>(
      context,
      title: "What's $name like?",
      body: (ctx) => SaysPicker(says: says, pet: pet),
      footer: (ctx) => SaysSummary(says: says, onDone: () => Navigator.of(ctx).pop()),
    ).whenComplete(says.dispose);
  }
}

class _BackPill extends StatelessWidget {
  final VoidCallback? onBack;
  const _BackPill({this.onBack});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: DecoratedBox(
          decoration: floating(999),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 46,
                child: Padding(
                  padding: const EdgeInsets.only(left: 14, right: 18),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const PxIcon('back', size: 14),
                    const SizedBox(width: 8),
                    Text('All pets', style: px(15, w: 600)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The web on narrow windows: opens the sheet with both app buttons.
class _GetAppRow extends StatelessWidget {
  const _GetAppRow();

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () => showGetApp(context),
        height: 48,
        radius: 18,
        color: C.bar,
        border: Border.all(color: C.quietEdge, width: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const PxIcon('download', size: 14, color: C.accent),
          const SizedBox(width: 10),
          Text('Get the app', style: px(15, w: 600)),
        ]),
      );
}

class _Header extends StatelessWidget {
  final Pet pet;
  final String name;
  final bool viewMode;
  final VoidCallback onBoop;
  const _Header({required this.pet, required this.name, required this.viewMode, required this.onBoop});

  @override
  Widget build(BuildContext context) {
    // Long names shrink a little rather than being cut off.
    final title = FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(name, maxLines: 1, style: pageTitleStyle(24)));
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(children: [
        Expanded(
          child: viewMode
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  title,
                  const SizedBox(height: 3),
                  Text('Not adopted yet', style: px(13, color: C.mute, height: 1.2)),
                ])
              : Row(children: [
                  Flexible(child: title),
                  Semantics(
                    button: true,
                    label: 'Give a nickname',
                    child: Tooltip(
                      message: 'Give a nickname',
                      excludeFromSemantics: true,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          onTap: () => _nickname(context, pet),
                          borderRadius: BorderRadius.circular(12),
                          child: const SizedBox(width: 40, height: 36, child: Center(child: PxIcon('pencil', size: 16, color: C.mute))),
                        ),
                      ),
                    ),
                  ),
                ]),
        ),
        const SizedBox(width: 6),
        _BoopButton(petId: pet.id, name: name, onBoop: onBoop),
      ]),
    );
  }

  void _nickname(BuildContext context, Pet pet) {
    final ctl = TextEditingController(text: Pp.state.nameOf(pet.id, pet.name));
    showPxSheet<void>(
      context,
      title: 'Give a nickname',
      body: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final bad = ctl.text.trim().isEmpty;
        void save() {
          if (bad) return;
          Pp.state.setNick(pet.id, ctl.text, pet.name);
          Navigator.of(ctx).pop();
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Nickname for your ${pet.name}', style: px(14, color: C.mute)),
          const SizedBox(height: 6),
          TextField(
            controller: ctl,
            autofocus: true,
            maxLength: 12,
            onChanged: (_) => set(() {}),
            onSubmitted: (_) => save(),
            style: px(17),
            cursorColor: C.accent,
            decoration: InputDecoration(
              filled: true,
              fillColor: C.surface,
              counterStyle: px(13, color: C.mute),
              helperText: bad ? null : 'Letters, numbers and spaces',
              helperStyle: px(13, color: C.mute),
              errorText: bad ? 'Add at least 1 character' : null,
              errorStyle: px(13, color: const Color(0xFFFF8FB1)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line, width: 2)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.sky, width: 2)),
              errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.error, width: 2)),
              focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.error, width: 2)),
            ),
          ),
          const SizedBox(height: 10),
          PrimaryButton('Save', onTap: bad ? null : save),
          const SizedBox(height: 10),
          SecondaryButton('Cancel', onTap: () => Navigator.of(ctx).pop()),
        ]);
      }),
    );
  }
}

/// The boop count, which is also a button that boops. However the pet gets
/// booped, the number pops and a "+1" floats up from it.
class _BoopButton extends StatefulWidget {
  final String petId;
  final String name;
  final VoidCallback onBoop;
  const _BoopButton({required this.petId, required this.name, required this.onBoop});

  @override
  State<_BoopButton> createState() => _BoopButtonState();
}

class _BoopButtonState extends State<_BoopButton> with SingleTickerProviderStateMixin {
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late int _count = _now;
  int _added = 1;

  int get _now => Pp.state.boops[widget.petId] ?? 0;

  @override
  void initState() {
    super.initState();
    Pp.state.boopTick.addListener(_changed);
  }

  @override
  void dispose() {
    Pp.state.boopTick.removeListener(_changed);
    _pop.dispose();
    super.dispose();
  }

  void _changed() {
    final n = _now;
    if (n == _count) return;
    final added = n - _count;
    setState(() {
      _count = n;
      _added = added;
    });
    if (added > 0 && !MediaQuery.of(context).disableAnimations) _pop.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final number = Text('$_count', style: px(20, w: 700, color: C.accent, height: 1));
    final plus = ExcludeSemantics(child: Text('+$_added', style: px(18, w: 700, color: C.accent, height: 1)));
    return Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
      Pressable(
        onTap: widget.onBoop,
        height: 38,
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        semanticLabel: 'Boop ${widget.name}',
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedBuilder(
            animation: _pop,
            // Up quickly, then settles.
            builder: (context, child) {
              final t = _pop.isAnimating ? (_pop.value / .45).clamp(0.0, 1.0) : 1.0;
              final up = t < .3 ? t / .3 : 1 - Curves.easeOut.transform((t - .3) / .7);
              return Transform.scale(scale: 1 + .18 * up, child: child);
            },
            child: number,
          ),
          const SizedBox(width: 5),
          Text(_count == 1 ? 'boop' : 'boops', style: px(12, color: C.mute, height: 1)),
        ]),
      ),
      Positioned(
        top: -14,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _pop,
            builder: (context, child) {
              if (!_pop.isAnimating) return const SizedBox.shrink();
              final t = _pop.value;
              return Transform.translate(
                offset: Offset(0, -22 * Curves.easeOut.transform(t)),
                child: Opacity(opacity: t < .55 ? 1 : (1 - t) / .45, child: child),
              );
            },
            child: plus,
          ),
        ),
      ),
    ]);
  }
}

class _SaysRow extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _SaysRow({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        height: 52,
        radius: 18,
        semanticLabel: 'Personality: $label. Change',
        // "Personality" on top, the choice below, so long names like
        // "This week in history" fit (and end in "…" if they ever don't).
        child: Row(children: [
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Personality', style: px(12, color: C.mute, height: 1.1)),
              const SizedBox(height: 3),
              Row(children: [
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(15, w: 600, height: 1.15))),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          const PxIcon('chevron', size: 12, color: C.mute),
        ]),
      );
}

/// Adopts straight away with a free spot; with three pets, asks who goes back.
class _Adopt extends StatelessWidget {
  final Pet pet;
  final ValueChanged<String>? onAdopted;
  const _Adopt({required this.pet, this.onAdopted});

  @override
  Widget build(BuildContext context) => PrimaryButton('Adopt ${pet.name}', height: 48, onTap: () {
        final s = Pp.state;
        if (s.full) {
          _swap(context);
          return;
        }
        s.adopt(pet.id);
        toast(context, '${pet.name} joined your pets');
        onAdopted?.call(pet.id);
      });

  void _swap(BuildContext context) {
    String? out;
    showPxSheet<void>(
      context,
      title: 'Who goes back?',
      body: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final mine = Pp.state.adopted.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
        final outPet = out == null ? null : Pp.reg.byId(out!);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${pet.name} takes their spot. They\'ll wait in All pets.', style: px(14, color: C.mute, height: 1.35)),
          const SizedBox(height: 14),
          Row(children: [
            for (var i = 0; i < mine.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Pressable(
                  onTap: () => set(() => out = mine[i].id),
                  selected: out == mine[i].id,
                  height: 100,
                  color: C.surface,
                  border: out == mine[i].id ? Border.all(color: C.accent, width: 3) : null,
                  padding: const EdgeInsets.all(6),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    PetSprite(mine[i], size: 48),
                    const SizedBox(height: 4),
                    Text(Pp.state.nameOf(mine[i].id, mine[i].name), overflow: TextOverflow.ellipsis, style: px(13)),
                  ]),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 14),
          PrimaryButton(
            outPet == null ? 'Pick one to swap' : 'Swap ${Pp.state.nameOf(outPet.id, outPet.name)} for ${pet.name}',
            onTap: outPet == null
                ? null
                : () {
                    Pp.state.swap(outPet.id, pet.id);
                    Navigator.of(ctx).pop();
                    toast(context, '${pet.name} joined your pets');
                    onAdopted?.call(pet.id);
                  },
          ),
          const SizedBox(height: 10),
          SecondaryButton('Not now', onTap: () => Navigator.of(ctx).pop()),
        ]);
      }),
    );
  }
}
