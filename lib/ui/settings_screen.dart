import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app.dart';
import '../core/tokens.dart';
import 'kit.dart';

/// Keep in step with pubspec.yaml `version`.
const appVersion = '0.1.0';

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
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
            const SizedBox(height: 8),
            card([
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (Pp.reg.byId('cat') != null) PetSprite(Pp.reg.byId('cat')!, size: 28),
                    const SizedBox(width: 10),
                    Text('What is this?', style: px(16)),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    'Quippets are tiny pixel pets with big opinions. Boop one and it says something: '
                    'a pun, a fortune, a fun fact, a riddle, or a roast you probably earned. '
                    'Pick up to three, give them silly names, and visit when your day needs a little nonsense. '
                    'No feeding, no guilt. They just like being booped.',
                    style: px(14, color: C.mute, height: 1.5),
                  ),
                ]),
              ),
              div,
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Made by Anurag', style: px(16)),
                  const SizedBox(height: 6),
                  Text(
                    'Hi! I\'m Anurag, a product designer in Bangalore. I made Quippets for fun, and to give '
                    'these pixel critters something to say. Come say hi, the pets would approve.',
                    style: px(14, color: C.mute, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: const [
                    _LinkChip('Twitter / X', 'https://x.com/anurag_kumar380'),
                    _LinkChip('LinkedIn', 'https://www.linkedin.com/in/anuragkumac3e9/'),
                    _LinkChip('Portfolio', 'https://anuragk.framer.website'),
                  ]),
                ]),
              ),
              div,
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Free and open source', style: px(16)),
                  const SizedBox(height: 6),
                  Text(
                    'Quippets is free, with no ads and no tracking. The whole thing is open source: '
                    'peek at the code, add a pet, write funnier lines, or make your own version.',
                    style: px(14, color: C.mute, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    link: true,
                    child: Material(
                      color: C.accent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        onTap: () => _open('https://github.com/anuragk47/quippets'),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text('View source on GitHub', style: px(14, w: 700, color: C.onAccent)),
                            const SizedBox(width: 8),
                            const PxIcon('chevron', size: 11, color: C.onAccent),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              div,
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Credits', style: px(16)),
                  const SizedBox(height: 6),
                  Text(
                    'The pets are drawn from Pixbits, a lovely pixel icon set by Jahanvi Singh, '
                    'shared under the MIT licence. The font is Pixelify Sans, under the SIL Open Font Licence. '
                    'Big thanks to both for making them free to use.',
                    style: px(14, color: C.mute, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: const [
                    _LinkChip('Pixbits icons', 'https://pixbits.iamjahanvi.com'),
                    _LinkChip('Pixbits on GitHub', 'https://github.com/iamjahanvi/pixel-icon-generator'),
                    _LinkChip('Pixelify Sans', 'https://fonts.google.com/specimen/Pixelify+Sans'),
                  ]),
                ]),
              ),
            ]),
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _confirmReset(context),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const PxIcon('restart', size: 14, color: Color(0xFFFF8FB1)),
                  const SizedBox(width: 8),
                  Text('Start over', style: px(15, color: const Color(0xFFFF8FB1))),
                ]),
              ),
            ),
            const SizedBox(height: 28),
            const Divider(height: 1, thickness: 1, color: C.raised),
            const SizedBox(height: 14),
            Center(
              child: Column(children: [
                Text('Quippets  \u00b7  Version $appVersion (web)', style: px(12, w: 600, color: C.mute)),
                const SizedBox(height: 2),
                Text('Your pets are saved in this browser.', style: px(11, color: C.mute)),
              ]),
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

void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);


class _LinkChip extends StatelessWidget {
  final String label;
  final String url;
  const _LinkChip(this.label, this.url);

  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        child: Material(
          color: C.raised,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: () => _open(url),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(label, style: px(13, w: 600)),
                const SizedBox(width: 6),
                const PxIcon('chevron', size: 10, color: C.mute),
              ]),
            ),
          ),
        ),
      );
}
