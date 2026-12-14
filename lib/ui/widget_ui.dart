import 'package:material_ui/material_ui.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widget_bridge.dart';
import '../core/widget_sync.dart';
import 'kit.dart';
import 'pickers.dart';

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

/// Customise one home-screen widget: who lives there. Opened from Android's
/// long-press "Customise" and from a widget whose pet moved out. What the pet
/// says is set on its page, and sound and haptics in Settings.
Future<void> showWidgetCustomise(BuildContext context, int widgetId) async {
  final cfg = await WidgetSync.i.config(widgetId) ?? {};
  if (!context.mounted) return;
  final mine = Pp.state.adopted.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
  String? pet = cfg['pet'] as String?;
  if (pet == null || !Pp.state.isAdopted(pet)) pet = mine.isEmpty ? null : mine.first.id;

  await showPxSheet<void>(
    context,
    title: 'Customise widget',
    body: (ctx) => StatefulBuilder(builder: (ctx, set) {
      if (mine.isEmpty || pet == null) {
        return Text('Adopt a pet first, then pick who lives on this widget.', style: px(15, color: C.mute, height: 1.4));
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Who lives here?', style: px(14, color: C.mute)),
        const SizedBox(height: 8),
        Row(children: [
          for (var i = 0; i < mine.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: PetChoice(
                pet: mine[i],
                selected: pet == mine[i].id,
                onTap: () => set(() => pet = mine[i].id),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 18),
        PrimaryButton('Save', onTap: () async {
          Navigator.of(ctx).pop();
          await WidgetSync.i.saveConfig(widgetId, pet: pet!);
        }),
      ]);
    }),
  );
}
