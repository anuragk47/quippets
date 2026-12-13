import 'package:flutter/material.dart';

import '../core/app.dart';
import '../core/tokens.dart';
import 'kit.dart';

class SettingsScreen extends StatelessWidget {
  final VoidCallback onChangePets;
  final bool wide;
  const SettingsScreen({super.key, required this.onChangePets, this.wide = false});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Pp.state,
      builder: (context, _) {
        final s = Pp.state;
        Widget card(List<Widget> children) => Container(
              decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(16)),
              clipBehavior: Clip.antiAlias,
              child: Material(color: Colors.transparent, child: Column(children: children)),
            );
        Widget link(String label, VoidCallback onTap) => InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                child: Row(children: [
                  Expanded(child: Text(label, style: px(16))),
                  const PxIcon('chevron', size: 12, color: C.mute),
                ]),
              ),
            );
        const div = Divider(height: 1, thickness: 1, color: C.raised);
        return ListView(
          padding: EdgeInsets.fromLTRB(wide ? 32 : 20, 8, wide ? 32 : 20, 24),
          children: [
            Text('Settings', style: titleStyle(30)),
            const SizedBox(height: 18),
            card([
              SwitchRow(label: 'Sound', help: 'Every boop, purr and fanfare', value: s.sound, onChanged: s.setSound),
              div,
              SwitchRow(label: 'Haptics', help: 'A light tick on every boop, where supported', value: s.haptics, onChanged: s.setHaptics),
              div,
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Animations', style: px(16)),
                  Text('Follow your device or browser\'s reduce-motion setting.', style: px(13, color: C.mute)),
                ]),
              ),
            ]),
            const SizedBox(height: 18),
            card([
              link('Change my pets', onChangePets),
              div,
              link('Get the app (widgets!)', () => showGetApp(context)),
            ]),
            const SizedBox(height: 22),
            Text('About', style: px(14, color: C.ink)),
            const SizedBox(height: 6),
            Text('Creature icons from Pixbits by Jahanvi Singh, MIT licence.\nFont: Pixelify Sans, SIL Open Font Licence.\nQuippets v0.1 (web). Your pets are saved in this browser.',
                style: px(13, color: C.mute, height: 1.5)),
            const SizedBox(height: 22),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _confirmReset(context),
                child: Text('Start over', style: px(15, color: const Color(0xFFFF8FB1))),
              ),
            ),
          ],
        );
      },
    );
  }

  void _confirmReset(BuildContext context) {
    showPxSheet<void>(
      context,
      title: 'Start over?',
      body: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('This clears your pets, nicknames and boops from this browser. It can\'t be undone.', style: px(15, color: C.mute, height: 1.4)),
        const SizedBox(height: 16),
        PrimaryButton('Start over', onTap: () {
          Navigator.of(ctx).pop();
          Pp.state.reset();
        }),
        const SizedBox(height: 10),
        SecondaryButton('Keep my pets', onTap: () => Navigator.of(ctx).pop()),
      ]),
    );
  }
}
