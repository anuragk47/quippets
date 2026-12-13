import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../stage/pet_stage.dart';
import 'kit.dart';
import 'share_card.dart';
import 'widget_ui.dart';

/// A pet's page. [viewMode] = not adopted yet (opened from All pets):
/// you can boop it and change what it says, then adopt or swap.
class PetScreen extends StatelessWidget {
  final String petId;
  final bool viewMode;
  final bool wide;
  final VoidCallback? onBack;
  final ValueChanged<String>? onAdopted;

  /// Wraps the stage so a parent can tell gestures on it (toss) from swipes.
  final GlobalKey? stageKey;
  const PetScreen({super.key, required this.petId, this.viewMode = false, this.wide = false, this.onBack, this.onAdopted, this.stageKey});

  @override
  Widget build(BuildContext context) {
    final pet = Pp.reg.byId(petId);
    if (pet == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: Pp.state,
      builder: (context, _) {
        final s = Pp.state;
        final name = s.nameOf(pet.id, pet.name);
        final mode = catFromName(s.says[pet.id]);
        final stageWidget = PetStage(
          key: ValueKey('stage-${pet.id}'),
          pet: pet,
          displayName: name,
          nextLine: () => Pp.picker.next(pet, catFromName(Pp.state.says[pet.id]), Pp.state.nameOf(pet.id, pet.name)),
          cheesyLine: () => Pp.picker.cheesy(pet),
          onBoop: () {
            Pp.state.boop(pet.id);
          },
          onLine: (l) => lastLineOf(pet.id).value = l,
        );
        final stage = KeyedSubtree(key: stageKey, child: stageWidget);
        final header = _Header(pet: pet, name: name, viewMode: viewMode);
        final saysRow = _SaysRow(label: catMeta[mode]!.label, dot: catMeta[mode]!.dot, onTap: () => _openSays(context, pet, name));
        final share = ShareButton(key: ValueKey('share-${pet.id}'), pet: pet, name: name, labelled: wide);
        // Phones: "They say" with a square share button beside it.
        // Wide: a full "Share" button under "They say".
        final says = wide
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [saysRow, const SizedBox(height: 10), share])
            : Row(children: [Expanded(child: saysRow), const SizedBox(width: 8), share]);
        final cta = _Cta(pet: pet, viewMode: viewMode, onAdopted: onAdopted);
        const hints = _Hints();

        if (wide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(32, 12, 32, 32),
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: stage),
              const SizedBox(width: 28),
              SizedBox(
                width: 340,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (viewMode) _BackLink(onBack: onBack),
                  header,
                  const SizedBox(height: 20),
                  says,
                  const SizedBox(height: 16),
                  hints,
                  const Spacer(),
                  cta,
                ]),
              ),
            ]),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (viewMode) _BackLink(onBack: onBack),
            header,
            const SizedBox(height: 12),
            Expanded(child: stage),
            const SizedBox(height: 8),
            hints,
            const SizedBox(height: 10),
            says,
            const SizedBox(height: 12),
            cta,
          ]),
        );
      },
    );
  }

  void _openSays(BuildContext context, Pet pet, String name) {
    showPxSheet<void>(
      context,
      title: 'What should $name say?',
      body: (ctx) => LayoutBuilder(builder: (ctx, box) {
        const cols = 2;
        final current = catFromName(Pp.state.says[pet.id]);
        final tiles = Cat.values.map((c) {
          final m = catMeta[c]!;
          final on = c == current;
          return SizedBox(
            width: (box.maxWidth - 8 * (cols - 1)) / cols,
            height: 74,
            child: Pressable(
              onTap: () {
                Pp.state.setSays(pet.id, c.name);
                Navigator.of(ctx).pop();
              },
              selected: on,
              radius: 12,
              color: on ? C.raised : C.surface,
              // Same border width on every tile so content never shifts.
              border: Border.all(color: on ? C.accent : C.surface, width: 2),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 6, height: 6, color: m.dot),
                  const SizedBox(width: 6),
                  Flexible(child: Text(m.label, overflow: TextOverflow.ellipsis, style: px(15, w: 600))),
                ]),
                const SizedBox(height: 2),
                Text(m.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: px(12, color: C.mute, height: 1.3)),
              ]),
            ),
          );
        }).toList();
        return Wrap(spacing: 8, runSpacing: 8, children: tiles);
      }),
    );
  }
}

class _BackLink extends StatelessWidget {
  final VoidCallback? onBack;
  const _BackLink({this.onBack});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: onBack,
          icon: const PxIcon('back', size: 14, color: C.mute),
          label: Text('All pets', style: px(15, color: C.mute)),
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.only(right: 10),
            alignment: Alignment.centerLeft,
          ),
        ),
      );
}

class _Header extends StatelessWidget {
  final Pet pet;
  final String name;
  final bool viewMode;
  const _Header({required this.pet, required this.name, required this.viewMode});

  @override
  Widget build(BuildContext context) {
    final s = Pp.state;
    final boops = s.boops[pet.id] ?? 0;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(child: Text(name, overflow: TextOverflow.ellipsis, style: pageTitleStyle())),
            if (!viewMode)
              IconButton(
                tooltip: 'Give a nickname',
                onPressed: () => _nickname(context, pet),
                icon: const PxIcon('pencil', size: 16, color: C.mute),
              ),
          ]),
          Text(
            viewMode ? 'Not adopted yet. Boop away.' : (name != pet.name ? 'Your ${pet.name}' : Pp.reg.collectionOf(pet).name == 'Everyone' ? 'Your pet' : Pp.reg.collectionOf(pet).name),
            style: px(14, color: C.mute),
          ),
        ]),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$boops', style: px(26, w: 700, color: C.accent, height: 1)),
          Text(boops == 1 ? 'boop' : 'boops', style: px(13, color: C.mute)),
        ]),
    ]);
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

class _SaysRow extends StatelessWidget {
  final String label;
  final Color dot;
  final VoidCallback onTap;
  const _SaysRow({required this.label, required this.dot, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        height: 56,
        color: C.surface,
        semanticLabel: 'They say: $label. Change',
        child: Row(children: [
          Text('They say', style: px(15, color: C.mute)),
          const Spacer(),
          Container(width: 6, height: 6, color: dot),
          const SizedBox(width: 6),
          Text(label, style: px(15, w: 600)),
          const SizedBox(width: 8),
          const PxIcon('chevron', size: 12, color: C.mute),
        ]),
      );
}

class _Hints extends StatelessWidget {
  const _Hints();

  @override
  Widget build(BuildContext context) => Text(
        'Tap to boop · Hold to pet · Drag to toss · Tap 5× fast',
        textAlign: TextAlign.center,
        style: px(12, color: C.mute),
      );
}

class _Cta extends StatelessWidget {
  final Pet pet;
  final bool viewMode;
  final ValueChanged<String>? onAdopted;
  const _Cta({required this.pet, required this.viewMode, this.onAdopted});

  @override
  Widget build(BuildContext context) {
    final s = Pp.state;
    if (!viewMode) {
      // Web: nothing here ("Get the app" is in the header). Android app:
      // "Add to home screen", hidden once a widget shows this pet.
      return AddToHomeButton(pet: pet);
    }
    if (!s.full) {
      return PrimaryButton('Adopt ${pet.name}', onTap: () {
        s.adopt(pet.id);
        toast(context, '${pet.name} joined your pets');
        onAdopted?.call(pet.id);
      });
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PrimaryButton('Adopt ${pet.name}', onTap: () => _swap(context)),
      const SizedBox(height: 6),
      Text('You have 3 pets. One goes back to All pets.', textAlign: TextAlign.center, style: px(13, color: C.mute)),
    ]);
  }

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
