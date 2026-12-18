import 'package:material_ui/material_ui.dart';

import '../core/app.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import 'kit.dart';

/// What a pet says, while the personality sheet is open. Changes save as
/// they're made; [fellBack] is set when the last tick was taken off and the
/// pet went back to Random, so the footer can say why.
class SaysController extends ValueNotifier<Says> {
  SaysController(super.value);
  bool fellBack = false;

  void pickRandom() {
    fellBack = false;
    value = Says.random;
  }

  void toggle(Cat c) => _set(value.cats.contains(c) ? ({...value.cats}..remove(c)) : {...value.cats, c});

  /// Whole personality: tick all of it, or untick all of it if it's all on.
  void toggleAll(Personality p) {
    final all = p.cats.every(value.cats.contains);
    _set(all ? ({...value.cats}..removeAll(p.cats)) : {...value.cats, ...p.cats});
  }

  void _set(Set<Cat> cats) {
    fellBack = cats.isEmpty && !value.isRandom;
    value = Says(cats);
  }
}

/// The personality sheet: Random on top (either-or, round), then every
/// personality as a card with its kinds of lines as tick boxes (square, any
/// mix). Ticking a whole personality's box ticks all its lines; ticking
/// anything turns Random off; unticking the last one turns it back on.
class SaysPicker extends StatelessWidget {
  final SaysController says;
  const SaysPicker({super.key, required this.says});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Says>(
        valueListenable: says,
        builder: (context, v, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _RandomTile(on: v.isRandom, onTap: says.pickRandom),
          const SizedBox(height: 18),
          Row(children: [
            const Expanded(child: Divider(color: C.raised, height: 1, thickness: 2)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('or mix your own', style: px(13, w: 700, color: C.mute))),
            const Expanded(child: Divider(color: C.raised, height: 1, thickness: 2)),
          ]),
          const SizedBox(height: 8),
          Text('Tick a whole personality, or single kinds of lines from any of them.', textAlign: TextAlign.center, style: px(13, color: C.mute, height: 1.35)),
          const SizedBox(height: 14),
          for (final p in personalities) ...[
            _PersonalityCard(p: p, picked: v.cats, onAll: () => says.toggleAll(p), onCat: says.toggle),
            const SizedBox(height: 10),
          ],
        ]),
      );
}

/// Round = pick one of (Random or your mix). Square boxes below = tick any.
class _RandomTile extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  const _RandomTile({required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        selected: on,
        radius: 14,
        color: on ? C.raised : C.surface,
        border: Border.all(color: on ? C.accent : C.surface, width: 2),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        semanticLabel: on ? 'Random, on' : 'Random. Turns off your mix',
        child: Row(children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? C.accent : C.line, width: 3)),
            child: on ? Center(child: Container(width: 10, height: 10, decoration: const BoxDecoration(color: C.accent, shape: BoxShape.circle))) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Random', style: px(17, w: 700)),
              const SizedBox(height: 2),
              Text(on ? 'A bit of everything, a surprise every boop' : 'Tap to go back to a bit of everything', style: px(13, color: C.mute, height: 1.3)),
            ]),
          ),
        ]),
      );
}

enum _Tick { none, some, all }

/// A square tick box: filled with a tick when on, a dash when only some of a
/// personality is on, an outline when off.
class _Box extends StatelessWidget {
  final _Tick t;
  final double size;
  const _Box(this.t, {this.size = 24});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: t == _Tick.all ? C.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(size * .22),
          border: Border.all(color: t == _Tick.none ? C.line : C.accent, width: size >= 22 ? 3 : 2.5),
        ),
        child: switch (t) {
          _Tick.all => Center(child: PxIcon('check', size: size * .5, color: C.onAccent)),
          _Tick.some => Center(child: Container(width: size * .45, height: size * .14, color: C.accent)),
          _Tick.none => null,
        },
      );
}

class _PersonalityCard extends StatelessWidget {
  final Personality p;
  final Set<Cat> picked;
  final VoidCallback onAll;
  final ValueChanged<Cat> onCat;
  const _PersonalityCard({required this.p, required this.picked, required this.onAll, required this.onCat});

  @override
  Widget build(BuildContext context) {
    final n = p.cats.where(picked.contains).length;
    final t = n == 0 ? _Tick.none : (n == p.cats.length ? _Tick.all : _Tick.some);
    final single = p.cats.length == 1;
    return Container(
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t == _Tick.all ? C.accent.withAlpha(110) : C.surface, width: 2),
      ),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // The whole personality: one tap ticks (or unticks) all its lines.
        Semantics(
          button: true,
          checked: t == _Tick.all,
          label: '${p.name}, ${p.vibe}. ${t == _Tick.all ? 'All on' : (t == _Tick.some ? '$n of ${p.cats.length} on' : 'Off')}',
          child: ExcludeSemantics(
            child: InkWell(
              onTap: onAll,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Row(children: [
                  _Box(t),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: px(17, w: 700)),
                      Text(p.vibe, style: px(13, color: C.mute, height: 1.3)),
                    ]),
                  ),
                  if (!single) Text(t == _Tick.all ? 'All' : '$n/${p.cats.length}', style: px(13, w: 700, color: t == _Tick.none ? C.line : C.accent)),
                ]),
              ),
            ),
          ),
        ),
        // Its kinds of lines, each on its own. (A personality with only one
        // kind, like Just a pet, is ticked from the header alone.)
        if (!single)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
            // Two per row, so a personality takes one or two rows.
            child: LayoutBuilder(builder: (ctx, box) {
              final w = (box.maxWidth - 8) / 2;
              return Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in p.cats) SizedBox(width: w, child: _CatChip(c: c, on: picked.contains(c), onTap: () => onCat(c))),
              ]);
            }),
          ),
      ]),
    );
  }
}

class _CatChip extends StatelessWidget {
  final Cat c;
  final bool on;
  final VoidCallback onTap;
  const _CatChip({required this.c, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final m = catMeta[c]!;
    return Semantics(
      checked: on,
      button: true,
      label: '${m.label}. ${m.desc}',
      child: ExcludeSemantics(
        child: Pressable(
          onTap: onTap,
          selected: on,
          height: 48,
          radius: 10,
          color: on ? C.raised : C.bg,
          border: Border.all(color: on ? C.accent : C.raised, width: 2),
          padding: const EdgeInsets.fromLTRB(10, 0, 12, 0),
          child: Row(children: [
            _Box(on ? _Tick.all : _Tick.none, size: 18),
            const SizedBox(width: 9),
            Container(width: 6, height: 6, color: m.dot),
            const SizedBox(width: 6),
            Expanded(child: Text(m.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: px(14, w: 600, height: 1.15))),
          ]),
        ),
      ),
    );
  }
}

/// Pinned under the sheet: what the pet will say now, and Done.
class SaysSummary extends StatelessWidget {
  final SaysController says;
  final VoidCallback onDone;
  const SaysSummary({super.key, required this.says, required this.onDone});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Says>(
        valueListenable: says,
        builder: (context, v, _) {
          final String sub;
          if (says.fellBack) {
            sub = "Nothing's ticked, so it's back to Random.";
          } else if (v.isRandom) {
            sub = 'Every kind of line except sounds.';
          } else if (v.cats.length == 1) {
            sub = catMeta[v.cats.first]!.desc;
          } else {
            sub = v.ordered.map((c) => catMeta[c]!.label).join(', ');
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              liveRegion: true,
              child: Row(children: [
                for (final d in v.dots(max: 6)) ...[Container(width: 7, height: 7, color: d), const SizedBox(width: 3)],
                const SizedBox(width: 5),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(v.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(16, w: 700)),
                    Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: px(13, color: says.fellBack ? C.accent : C.mute, height: 1.3)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            PrimaryButton('Done', onTap: onDone),
          ]);
        },
      );
}

/// One of your pets as a selectable tile (widget Customise).
class PetChoice extends StatelessWidget {
  final Pet pet;
  final bool selected;
  final VoidCallback onTap;
  const PetChoice({super.key, required this.pet, required this.selected, required this.onTap});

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
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            PetSprite(pet, size: 40),
            const SizedBox(height: 4),
            Text(Pp.state.nameOf(pet.id, pet.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: px(13, w: selected ? 700 : 400)),
          ]),
        ),
      );
}
