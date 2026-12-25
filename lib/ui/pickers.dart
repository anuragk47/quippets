import 'package:material_ui/material_ui.dart';

import '../core/app.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../stage/face.dart' show Mood;
import 'kit.dart';
import 'personality_face.dart';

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
/// personality as an open card with its traits as tick boxes (square, any
/// mix). Ticking a personality picks all its traits; picking anything turns
/// Random off; unpicking the last one turns it back on. Beside each one,
/// [pet] shows the face (and sometimes the outfit) that goes with it.
class SaysPicker extends StatelessWidget {
  final SaysController says;
  final Pet pet;
  const SaysPicker({super.key, required this.says, required this.pet});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Says>(
        valueListenable: says,
        builder: (context, v, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _RandomTile(pet: pet, on: v.isRandom, onTap: says.pickRandom),
          const SizedBox(height: 20),
          Text('Or build a personality', style: px(15, w: 700)),
          const SizedBox(height: 2),
          Text('Pick a whole personality, or mix traits from different ones.', style: px(13, color: C.mute, height: 1.35)),
          const SizedBox(height: 12),
          for (final p in personalities) ...[
            _PersonalityCard(pet: pet, p: p, picked: v.cats, onAll: () => says.toggleAll(p), onCat: says.toggle),
            const SizedBox(height: 10),
          ],
        ]),
      );
}

/// Round = pick one of (Random or your mix). Square boxes below = tick any.
class _RandomTile extends StatelessWidget {
  final Pet pet;
  final bool on;
  final VoidCallback onTap;
  const _RandomTile({required this.pet, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        selected: on,
        radius: 14,
        color: on ? C.raised : C.surface,
        border: Border.all(color: on ? C.accent : C.surface, width: 2),
        padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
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
              Text(catMeta[Cat.random]!.desc, style: px(13, color: C.mute, height: 1.3)),
            ]),
          ),
          const SizedBox(width: 8),
          PersonalityFace(pet, mood: Mood.dizzy),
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

/// One personality, always open: its own tick box (all, some or none of its
/// traits) and below it each trait with its own tick box, all on one left edge.
class _PersonalityCard extends StatelessWidget {
  final Pet pet;
  final Personality p;
  final Set<Cat> picked;
  final VoidCallback onAll;
  final ValueChanged<Cat> onCat;
  const _PersonalityCard({required this.pet, required this.p, required this.picked, required this.onAll, required this.onCat});

  @override
  Widget build(BuildContext context) {
    final n = p.cats.where(picked.contains).length;
    final t = n == 0 ? _Tick.none : (n == p.cats.length ? _Tick.all : _Tick.some);
    return Container(
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t == _Tick.all ? C.accent.withAlpha(110) : C.surface, width: 2),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _TickRow(
          box: _Box(t),
          title: p.name,
          sub: p.vibe,
          big: true,
          trailing: PersonalityFace(pet, mood: p.mood, wear: p.wear),
          checked: t == _Tick.all,
          semantics: '${p.name}, ${p.vibe}. ${t == _Tick.all ? 'All picked' : (t == _Tick.some ? '$n of ${p.cats.length} picked' : 'Not picked')}',
          onTap: onAll,
        ),
        Container(height: 2, color: C.raised, margin: const EdgeInsets.fromLTRB(14, 2, 14, 4)),
        for (final c in p.cats)
          _TickRow(
            box: _Box(picked.contains(c) ? _Tick.all : _Tick.none, size: 20),
            title: catMeta[c]!.label,
            sub: catMeta[c]!.desc,
            checked: picked.contains(c),
            semantics: '${catMeta[c]!.label}. ${catMeta[c]!.desc}',
            onTap: () => onCat(c),
          ),
      ]),
    );
  }
}

/// A tick box with a name and a short description beside it, left aligned.
/// The whole row is the tap target.
class _TickRow extends StatelessWidget {
  final Widget box;
  final String title;
  final String sub;
  final bool big;
  final Widget? trailing;
  final bool checked;
  final String semantics;
  final VoidCallback onTap;
  const _TickRow({required this.box, required this.title, required this.sub, this.big = false, this.trailing, required this.checked, required this.semantics, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: checked,
        label: semantics,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: big ? 56 : 48),
              child: Padding(
                padding: EdgeInsets.fromLTRB(14, trailing == null ? (big ? 8 : 6) : 4, trailing == null ? 14 : 10, trailing == null ? (big ? 8 : 6) : 4),
                child: Row(children: [
                  SizedBox(width: 24, child: Center(child: box)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(title, style: px(big ? 17 : 15, w: big ? 700 : 600)),
                      Text(sub, style: px(big ? 13 : 12, color: C.mute, height: 1.3)),
                    ]),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                ]),
              ),
            ),
          ),
        ),
      );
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
            sub = "Nothing's picked, so it's back to Random.";
          } else if (v.isRandom) {
            sub = 'A bit of every personality.';
          } else if (v.cats.length == 1) {
            final c = catMeta[v.cats.first]!;
            sub = v.label == 'Custom' ? '${c.label}: ${c.desc[0].toLowerCase()}${c.desc.substring(1)}' : c.desc;
          } else {
            sub = v.ordered.map((c) => catMeta[c]!.label).join(', ');
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              liveRegion: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: px(16, w: 700)),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: px(13, color: says.fellBack ? C.accent : C.mute, height: 1.3)),
              ]),
            ),
            const SizedBox(height: 12),
            PrimaryButton('Done', onTap: onDone),
          ]);
        },
      );
}

/// One of your pets as a selectable tile (Add a widget, Customise).
class PetChoice extends StatelessWidget {
  final Pet pet;
  final bool selected;
  final VoidCallback onTap;

  /// A small line under the name.
  final String? note;
  const PetChoice({super.key, required this.pet, required this.selected, required this.onTap, this.note});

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
            FitName(Pp.state.nameOf(pet.id, pet.name), style: px(13, w: selected ? 700 : 400)),
            if (note != null) Text(note!, maxLines: 2, textAlign: TextAlign.center, style: px(11, color: C.mute, height: 1.15)),
          ]),
        ),
      );
}
