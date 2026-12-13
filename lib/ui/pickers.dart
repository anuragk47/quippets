import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import 'kit.dart';

/// The "What should they say?" grid: every category as an equal tile.
/// Used by the pet page and by the widget's Customise sheet.
class SaysGrid extends StatelessWidget {
  final Cat current;
  final ValueChanged<Cat> onPick;
  const SaysGrid({super.key, required this.current, required this.onPick});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, box) {
        const cols = 2;
        final tiles = Cat.values.map((c) {
          final m = catMeta[c]!;
          final on = c == current;
          return SizedBox(
            width: (box.maxWidth - 8 * (cols - 1)) / cols,
            height: 80,
            child: Pressable(
              onTap: () => onPick(c),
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
      });
}

/// One of your pets as a selectable tile (step 2, widget Customise).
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
