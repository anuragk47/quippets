import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/lines.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widget_bridge.dart';
import '../core/widget_sync.dart';
import 'kit.dart';

/// "Add to home screen" on an adopted pet's page (Android app). Hidden once
/// a widget already shows this pet.
class AddToHomeButton extends StatelessWidget {
  final Pet pet;
  const AddToHomeButton({super.key, required this.pet});

  @override
  Widget build(BuildContext context) {
    if (!WidgetBridge.supported) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: WidgetBridge.changes,
      builder: (context, _, __) => FutureBuilder<Set<String>>(
        future: WidgetSync.i.petsOnWidgets(),
        builder: (context, snap) {
          if (!snap.hasData || snap.data!.contains(pet.id)) return const SizedBox.shrink();
          final name = Pp.state.nameOf(pet.id, pet.name);
          return SecondaryButton('Add $name to home screen', icon: const PxIcon('plus', size: 14), onTap: () async {
            final ok = await WidgetSync.i.addToHomeScreen(pet);
            if (!ok && context.mounted) toast(context, 'Long-press your home screen, tap Widgets, and find Quippets.');
          });
        },
      ),
    );
  }
}

/// Adds a widget for the pet you last looked at (Settings).
Future<void> addAWidget(BuildContext context) async {
  final id = Pp.state.lastPet ?? (Pp.state.adopted.isEmpty ? null : Pp.state.adopted.first);
  final pet = id == null ? null : Pp.reg.byId(id);
  if (pet == null) {
    toast(context, 'Adopt a pet first.');
    return;
  }
  final ok = await WidgetSync.i.addToHomeScreen(pet);
  if (!ok && context.mounted) toast(context, 'Long-press your home screen, tap Widgets, and find Quippets.');
}

/// Customise one home-screen widget: which pet, what it says, sound, bubble.
Future<void> showWidgetCustomise(BuildContext context, int widgetId) async {
  final cfg = await WidgetSync.i.config(widgetId) ?? {};
  if (!context.mounted) return;
  final mine = Pp.state.adopted.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
  String? pet = cfg['pet'] as String?;
  if (pet == null || !Pp.state.isAdopted(pet)) pet = mine.isEmpty ? null : mine.first.id;
  String? says = cfg['says'] as String?;
  bool sound = (cfg['sound'] as bool?) ?? true;
  bool bubble = (cfg['bubble'] as bool?) ?? true;

  await showPxSheet<void>(
    context,
    title: 'Customise widget',
    body: (ctx) => StatefulBuilder(builder: (ctx, set) {
      if (mine.isEmpty) {
        return Text('Adopt a pet first, then pick who lives on this widget.', style: px(15, color: C.mute, height: 1.4));
      }
      final current = says ?? Pp.state.says[pet] ?? Cat.random.name;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Who lives here', style: px(14, color: C.mute)),
        const SizedBox(height: 8),
        Row(children: [
          for (var i = 0; i < mine.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Pressable(
                onTap: () => set(() => pet = mine[i].id),
                selected: pet == mine[i].id,
                radius: 12,
                color: pet == mine[i].id ? C.raised : C.surface,
                border: Border.all(color: pet == mine[i].id ? C.accent : C.surface, width: 2),
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(children: [
                  PetSprite(mine[i], size: 40),
                  const SizedBox(height: 4),
                  Text(Pp.state.nameOf(mine[i].id, mine[i].name), overflow: TextOverflow.ellipsis, style: px(13)),
                ]),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 16),
        Text('What it says', style: px(14, color: C.mute)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final c in Cat.values)
            Pressable(
              onTap: () => set(() => says = c.name),
              selected: current == c.name,
              radius: 10,
              color: current == c.name ? C.raised : C.surface,
              border: Border.all(color: current == c.name ? C.accent : C.surface, width: 2),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 6, height: 6, color: catMeta[c]!.dot),
                const SizedBox(width: 6),
                Text(catMeta[c]!.label, style: px(13, w: 600)),
              ]),
            ),
        ]),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: Column(children: [
              SwitchRow(label: 'Sound', help: 'Plays on every boop', value: sound, onChanged: (v) => set(() => sound = v)),
              const Divider(height: 1, thickness: 1, color: C.raised),
              SwitchRow(label: 'Speech bubble', help: 'Show what they say', value: bubble, onChanged: (v) => set(() => bubble = v)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton('Save', onTap: () async {
          Navigator.of(ctx).pop();
          await WidgetSync.i.saveConfig(widgetId, pet: pet!, says: says, sound: sound, bubble: bubble);
        }),
      ]);
    }),
  );
}
