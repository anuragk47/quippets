import 'package:flutter/gestures.dart';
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
            Text('Settings', style: pageTitleStyle()),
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
                  Text('About the developer', style: px(16)),
                  const SizedBox(height: 6),
                  Text(
                    'Hi! I\'m Anurag, a product designer in Bangalore. I built Quippets, the website and the apps, '
                    'for fun, and to give these pixel critters something to say. Come say hi, the pets would approve.',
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
                  const _LinkChip('View source on GitHub', 'https://github.com/anuragk47/quippets'),
                ]),
              ),
              div,
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Credits', style: px(16)),
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(style: px(14, color: C.mute, height: 1.5), children: [
                      const TextSpan(text: 'Pet art from Pixbits by Jahanvi Singh ('),
                      _link('MIT licence', 'https://github.com/anuragk47/quippets/blob/main/THIRD_PARTY_LICENSE_PIXBITS.txt'),
                      const TextSpan(text: ').\nFont is Pixelify Sans by Stefie Justprince ('),
                      _link('SIL Open Font Licence', 'https://github.com/anuragk47/quippets/blob/main/assets/fonts/OFL.txt'),
                      const TextSpan(text: ').\nNumbers use Silkscreen by Jason Kottke ('),
                      _link('SIL Open Font Licence', 'https://github.com/anuragk47/quippets/blob/main/assets/fonts/OFL-Silkscreen.txt'),
                      const TextSpan(text: ').'),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: const [
                    _LinkChip('Icons: Pixbits', 'https://pixbits.iamjahanvi.com'),
                    _LinkChip('Add your own pets', 'https://github.com/iamjahanvi/pixel-icon-generator'),
                    _LinkChip('Font: Pixelify Sans', 'https://fonts.google.com/specimen/Pixelify+Sans'),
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


TextSpan _link(String label, String url) => TextSpan(
      text: label,
      style: px(14, color: C.ink, height: 1.5).copyWith(decoration: TextDecoration.underline, decorationColor: C.mute),
      recognizer: TapGestureRecognizer()..onTap = () => _open(url),
      mouseCursor: SystemMouseCursors.click,
    );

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
