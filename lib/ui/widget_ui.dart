import 'package:material_ui/material_ui.dart';

import '../core/app.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widget_bridge.dart';
import '../core/widget_sync.dart';
import 'kit.dart';
import 'pickers.dart';

/// "Add to home screen" in an adopted pet's card (Android and iOS apps).
/// Gone once a widget shows this pet, or for every pet once it's dismissed.
class HomeOffer extends StatelessWidget {
  final Pet pet;
  const HomeOffer({super.key, required this.pet});

  @override
  Widget build(BuildContext context) {
    if (!WidgetBridge.supported || Pp.state.hideHomeOffer) return const SizedBox.shrink();
    return ValueListenableBuilder<int>(
      valueListenable: WidgetBridge.changes,
      builder: (context, _, __) => FutureBuilder<Set<String>>(
        // What we knew last, so the row doesn't pop in after the page.
        initialData: WidgetSync.i.placed,
        future: WidgetSync.i.petsOnWidgets(),
        builder: (context, snap) {
          if (!snap.hasData || snap.data!.contains(pet.id)) return const SizedBox.shrink();
          final name = Pp.state.nameOf(pet.id, pet.name);
          return Container(
            height: 48,
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: C.quietEdge, width: 2)),
            child: Material(
              type: MaterialType.transparency,
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () => addToHomeScreen(context, pet),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: Row(children: [
                          const PxIcon('plus', size: 14, color: C.accent),
                          const SizedBox(width: 10),
                          // Long names shrink a little rather than being cut off.
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('Add $name to home screen', maxLines: 1, style: px(15, w: 600)),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Don\'t show this again',
                  child: InkWell(
                    onTap: Pp.state.dismissHomeOffer,
                    borderRadius: BorderRadius.circular(16),
                    child: const SizedBox(width: 44, child: Center(child: PxIcon('close', size: 12, color: C.mute))),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// "Add a widget" in Settings: asks whose, then adds it (Android) or shows how
/// (iOS). With one pet there's nothing to ask.
Future<void> addAWidget(BuildContext context) async {
  final mine = Pp.state.adopted.map((id) => Pp.reg.byId(id)).whereType<Pet>().toList();
  if (mine.isEmpty) {
    toast(context, 'Adopt a pet first.');
    return;
  }
  if (mine.length == 1) return addToHomeScreen(context, mine.first);
  final placed = await WidgetSync.i.petsOnWidgets();
  if (!context.mounted) return;
  // Start on the pet you last looked at, unless it has a widget and another doesn't.
  final last = mine.where((p) => p.id == Pp.state.lastPet).firstOrNull ?? mine.first;
  final first = placed.contains(last.id) ? mine.where((p) => !placed.contains(p.id)).firstOrNull ?? last : last;
  if (WidgetBridge.isIOS) return showAddWidgetHowTo(context, first, choices: mine, placed: placed);

  var pet = first;
  await showPxSheet<void>(
    context,
    title: 'Add a widget',
    body: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _PetChoices(label: 'Who goes on your home screen?', pets: mine, picked: pet, placed: placed, onPick: (p) => set(() => pet = p)),
        const SizedBox(height: 18),
        PrimaryButton('Add ${Pp.state.nameOf(pet.id, pet.name)} to home screen', onTap: () {
          Navigator.of(ctx).pop();
          addToHomeScreen(context, pet);
        }),
      ]),
    ),
  );
}

/// Adds a Wide widget for [pet]: Android asks the launcher to place one;
/// iOS doesn't let apps add widgets, so it shows how.
Future<void> addToHomeScreen(BuildContext context, Pet pet) async {
  if (WidgetBridge.isIOS) return showAddWidgetHowTo(context, pet);
  final ok = await WidgetSync.i.addToHomeScreen(pet);
  if (!ok && context.mounted) toast(context, 'Long-press your home screen, tap Widgets, and find Quippets.');
}

/// iOS: how to add the Wide widget and put [pet] on it. With [choices], you
/// first pick who it's for, and the steps follow.
Future<void> showAddWidgetHowTo(BuildContext context, Pet pet, {List<Pet> choices = const [], Set<String> placed = const {}}) {
  const steps = [
    'Touch and hold an empty spot on your home screen until the apps jiggle.',
    'Tap Edit at the top, then Add Widget (or the + button).',
    'Search for Quippets, pick Wide, and tap Add Widget.',
  ];
  return showPxSheet<void>(
    context,
    title: 'Add a widget',
    body: (ctx) => StatefulBuilder(builder: (ctx, set) {
      final name = Pp.state.nameOf(pet.id, pet.name);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (choices.length > 1)
          _PetChoices(label: 'Who goes on your home screen?', pets: choices, picked: pet, placed: placed, onPick: (p) => set(() => pet = p))
        else
          Row(children: [
            PetSprite(pet, size: 40),
            const SizedBox(width: 12),
            Expanded(child: Text('Here\'s how to put $name on your home screen.', style: px(15, height: 1.35))),
          ]),
        const SizedBox(height: 18),
        for (var i = 0; i < steps.length; i++) ...[
          _HowToStep(n: i + 1, text: steps[i]),
          const SizedBox(height: 10),
        ],
        _HowToStep(n: steps.length + 1, text: 'If it isn\'t $name, touch and hold the widget, tap Edit Widget, and pick $name.', pet: pet),
        const SizedBox(height: 14),
        Text('Then tap the widget to boop $name, right from your home screen.', style: px(14, color: C.mute, height: 1.4)),
        const SizedBox(height: 18),
        PrimaryButton('Got it', onTap: () => Navigator.of(ctx).pop()),
      ]);
    }),
  );
}

/// Your pets side by side, one picked. [placed]: pets already on a widget.
class _PetChoices extends StatelessWidget {
  final String label;
  final List<Pet> pets;
  final Pet picked;
  final Set<String> placed;
  final ValueChanged<Pet> onPick;
  const _PetChoices({required this.label, required this.pets, required this.picked, this.placed = const {}, required this.onPick});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: px(14, color: C.mute)),
        const SizedBox(height: 8),
        // Same height for every tile, with or without the note.
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < pets.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: PetChoice(
                  pet: pets[i],
                  selected: picked.id == pets[i].id,
                  note: placed.contains(pets[i].id) ? 'Has a widget' : null,
                  onTap: () => onPick(pets[i]),
                ),
              ),
            ],
          ]),
        ),
      ]);
}

class _HowToStep extends StatelessWidget {
  final int n;
  final String text;

  /// Shown at the end of the step, to say which pet to look for.
  final Pet? pet;
  const _HowToStep({required this.n, required this.text, this.pet});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(6)),
          child: Text('$n', style: px(14, w: 700, color: C.onAccent)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Padding(padding: const EdgeInsets.only(top: 3), child: Text(text, style: px(15, height: 1.35)))),
        if (pet != null) ...[const SizedBox(width: 10), PetSprite(pet!, size: 32)],
      ]);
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
        _PetChoices(label: 'Who lives here?', pets: mine, picked: mine.firstWhere((p) => p.id == pet, orElse: () => mine.first), onPick: (p) => set(() => pet = p.id)),
        const SizedBox(height: 18),
        PrimaryButton('Save', onTap: () async {
          Navigator.of(ctx).pop();
          await WidgetSync.i.saveConfig(widgetId, pet: pet!);
        }),
      ]);
    }),
  );
}
